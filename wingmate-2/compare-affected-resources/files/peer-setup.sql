-- SQL Scripts, schema WINGMATE. No new IAM grants or persistent tables.
create or replace package wm4_peers authid definer as
    procedure compare_live(p_alarm varchar2, p_start varchar2);
    procedure compare_example;
end;
/
create or replace package body wm4_peers as
    k constant varchar2(30) := 'WM4_PEERS';
    function utc_text(t timestamp) return varchar2 is
    begin return to_char(t,'YYYY-MM-DD"T"HH24:MI:SS"Z"'); end;

    procedure record_vm(src varchar2, role_name varchar2, vm varchar2, nm varchar2,
        t0 timestamp, scope_note varchar2, body_json clob, fail_note varchar2 default null) is
        status_text varchar2(100);
        samples number := 0; breaches number := 0; peak number; peak_ts timestamp;
        first_hit timestamp; streams number; conflicts number;
    begin
        if fail_note is not null then
            status_text := 'UNKNOWN: read failed';
        else
            -- Count streams before unnesting: do not silently combine streams for one VM.
            select count(*) into streams from json_table(body_json,'$[*]' error on error columns
                (rid varchar2(255) path '$.dimensions.resourceId')) s where s.rid=vm;
            if streams > 1 then
                status_text := 'UNKNOWN: multiple streams';
            else
                with points as (
                    select sys_extract_utc(to_utc_timestamp_tz(j.ts)) t, j.val
                    from json_table(body_json,'$[*]' error on error columns (
                       rid varchar2(255) path '$.dimensions.resourceId',
                       nested path '$.aggregatedDatapoints[*]' columns
                       (ts varchar2(64) path '$.timestamp', val number path '$.value'))) j
                    where j.rid=vm and j.val between 0 and 100
                ), minutes as (
                    select t, min(val) low_value, max(val) value_pct from points
                    where t>=t0 and t<t0+interval '20' minute and extract(second from t)=0
                    group by t
                )
                select count(*), count(case when value_pct>50 then 1 end), max(value_pct),
                       min(t) keep (dense_rank last order by value_pct),
                       min(case when value_pct>50 then t end),
                       count(case when low_value<>value_pct then 1 end)
                into samples,breaches,peak,peak_ts,first_hit,conflicts from minutes;
                status_text := case when conflicts>0 then 'UNKNOWN: conflicting points'
                    when breaches>0 then 'CROSSED'
                    when samples=20 then 'AT OR BELOW'
                    when samples=0 then 'NO DATA'
                    else 'INCOMPLETE: no observed breach' end;
            end if;
        end if;
        if status_text like 'UNKNOWN:%' then
            samples:=null; breaches:=null; peak:=null; peak_ts:=null; first_hit:=null;
        end if;
        apex_collection.add_member(p_collection_name=>k,p_c001=>src,p_c002=>role_name,
            p_c003=>vm,p_c004=>nm,p_c005=>status_text,p_c006=>utc_text(peak_ts),
            p_c007=>utc_text(first_hit),p_c008=>utc_text(t0),p_c009=>utc_text(t0+interval '20' minute),
            p_c010=>scope_note,p_c011=>fail_note,p_n001=>samples,p_n002=>breaches,p_n003=>peak);
    end;

    procedure compare_live(p_alarm varchar2, p_start varchar2) is
        a wm_lab2_alarms%rowtype; t0 timestamp; comp varchar2(255); prefix_id varchar2(128);
        host varchar2(512); scope_note varchar2(1000); payload varchar2(4000);
        request_body blob; resp dbms_cloud_types.resp; defn json_object_t;
        data clob; reply_array json_array_t; err varchar2(200); role_name varchar2(12); checked number:=0;
        start_txt varchar2(32); end_txt varchar2(32);
    begin
        apex_collection.create_or_truncate_collection(k);
        select * into a from wm_lab2_alarms where alarm_id=trim(p_alarm)
          and app_id=to_number(sys_context('APEX$SESSION','APP_ID'))
          and learner=sys_context('APEX$SESSION','APP_USER') and lower(learner) not in ('nobody','apex_public_user');
        if p_start is null or not regexp_like(p_start,'^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$')
            then raise_application_error(-20201,'Use the Lab 3 UTC start, YYYY-MM-DD HH24:MI.'); end if;
        t0:=to_timestamp(p_start,'FXYYYY-MM-DD HH24:MI');
        if t0+interval '20' minute>sys_extract_utc(systimestamp) then
            raise_application_error(-20202,'Wait until the 20-minute incident window ends.'); end if;
        if not regexp_like(a.region,'^[a-z]{2}-[a-z0-9-]+-[0-9]+$','c')
           or not regexp_like(a.alarm_id,'^ocid1\.alarm\.oc1\.[a-z0-9.-]+$','c') then
            raise_application_error(-20203,'Invalid Lab 2 registration.'); end if;
        prefix_id:=regexp_substr(a.vm_id,'^ocid1\.instance\.oc1\.[a-z0-9-]+\.'); -- regional OCID prefix
        if prefix_id is null then raise_application_error(-20203,'Expected a regional VM OCID.'); end if;
        host:='https://telemetry.'||a.region||'.oraclecloud.com/20180401/';
        resp:=dbms_cloud.send_request(credential_name=>'WINGMATE_OCI_CRED',uri=>host||'alarms/'||a.alarm_id,
            method=>dbms_cloud.method_get);
        if dbms_cloud.get_response_status_code(resp)<>200 then raise_application_error(-20204,'Cannot read alarm.'); end if;
        defn:=json_object_t.parse(dbms_cloud.get_response_text(resp)); defn.on_error(1);
        comp:=defn.get_string('metricCompartmentId');
        if comp is null or not regexp_like(comp,'^ocid1\.(compartment|tenancy)\.oc1\.[a-z0-9.-]+$','c')
            or nvl(defn.get_string('id'),'!')<>a.alarm_id
            or nvl(defn.get_string('namespace'),'!')<>'oci_computeagent'
            or nvl(defn.get_string('pendingDuration'),'!') not in ('PT1M','PT60S')
            or nvl(regexp_replace(defn.get_string('query'),'[[:space:]]',''),'!')<>
                'CpuUtilization[1m]{resourceId="'||a.vm_id||'"}.mean()>50' then
            raise_application_error(-20205,'Alarm scope or threshold differs from Lab 2.'); end if;
        start_txt:=utc_text(t0); end_txt:=utc_text(t0+interval '20' minute);
        for v in (
            select instance_id, instance_name, count(*) over () total from (
                select instance_id, max(instance_name) instance_name from compute_wingmate_overlay_v
                where compartment_id=comp and instr(instance_id,prefix_id)=1 and shape like 'VM.%'
                group by instance_id
            ) order by case when instance_id=a.vm_id then 0 else 1 end, instance_id
            fetch first 6 rows only
        ) loop
            checked:=checked+1;
            if checked=1 and v.instance_id<>a.vm_id then raise_application_error(-20206,'Target missing from scoped inventory.'); end if;
            role_name:=case when v.instance_id=a.vm_id then 'ALARM VM' else 'PEER' end;
            scope_note:=a.region||' | '||comp||' | showing '||least(v.total,6)||' of '||v.total||' inventory VMs | '||a.alarm_id;
            data:=null; err:=null;
            begin
                select json_object('namespace' value 'oci_computeagent','resolution' value '1m',
                   'query' value 'CpuUtilization[1m]{resourceId="'||v.instance_id||'"}.mean()',
                   'startTime' value start_txt,'endTime' value end_txt) into payload from dual;
                select to_blob(utl_raw.cast_to_raw(payload)) into request_body from dual;
                resp:=dbms_cloud.send_request(credential_name=>'WINGMATE_OCI_CRED',
                    uri=>host||'metrics/actions/summarizeMetricsData?compartmentId='||comp,
                    method=>dbms_cloud.method_post,headers=>'{"Content-Type":"application/json"}',body=>request_body);
                if dbms_cloud.get_response_status_code(resp)<>200 then raise_application_error(-20207,'Metric read failed'); end if;
                data:=dbms_cloud.get_response_text(resp);
                reply_array:=json_array_t.parse(data); -- reject a malformed/error document, not NO DATA
                if reply_array is null then raise_application_error(-20207,'Missing metric array'); end if;
                record_vm('LIVE',role_name,v.instance_id,v.instance_name,t0,scope_note,data);
            exception when others then
                err:='Metric query or response: '||sqlcode;
                record_vm('LIVE',role_name,v.instance_id,v.instance_name,t0,scope_note,null,err);
            end;
        end loop;
        if checked=0 then raise_application_error(-20206,'Target missing from scoped inventory.'); end if;
    end;

    procedure compare_example is
        t0 timestamp:=timestamp '2026-01-01 12:00:00'; pts json_array_t; row_obj json_object_t;
        series json_object_t; dims json_object_t; arr json_array_t; vm varchar2(40); val number;
    begin
        apex_collection.create_or_truncate_collection(k);
        for i in 1..5 loop
            vm:='example-'||i; pts:=json_array_t();
            for m in 0..19 loop
                if i<4 or (i=4 and m<4) then
                    val:=case when i=1 and m=4 then 77 when i=2 and m=6 then 51 when i=3 then 50 else 12 end;
                    row_obj:=json_object_t(); row_obj.put('timestamp',utc_text(t0+numtodsinterval(m,'MINUTE')));
                    row_obj.put('value',val); pts.append(row_obj);
                end if;
            end loop;
            dims:=json_object_t(); dims.put('resourceId',vm);
            series:=json_object_t(); series.put('dimensions',dims); series.put('aggregatedDatapoints',pts);
            arr:=json_array_t(); arr.append(series);
            record_vm('EXAMPLE ONLY',case when i=1 then 'ALARM VM' else 'PEER' end,
                vm,vm,t0,'Synthetic fixture; no tenancy access',arr.to_clob());
        end loop;
    end;
end;
/
