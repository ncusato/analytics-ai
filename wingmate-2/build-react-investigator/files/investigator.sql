-- Install in WINGMATE, after Lab 2. No table, credential or policy changes.
create or replace package wm3_case authid definer as
    function resource_info return clob;
    function monitoring_info return clob;
    function runbook_info return clob;
    procedure capture_snapshot(p_alarm varchar2, p_start varchar2, p_snapshot out clob);
    procedure ask(p_alarm varchar2, p_start varchar2, p_question varchar2,
                  p_answer out clob, p_evidence out clob);
end;
/
create or replace package body wm3_case as
    a wm_lab2_alarms%rowtype;
    t0 timestamp;
    active boolean := false;
    trace clob;
    calls pls_integer := 0;
    resource_seen boolean := false;
    monitor_seen boolean := false;
    breaches number := 0;
    firings number := 0;
    cached_metrics clob;

    procedure reset_case is
        empty_row wm_lab2_alarms%rowtype;
    begin
        active := false; a := empty_row; t0 := null; trace := null;
        calls := 0; resource_seen := false; monitor_seen := false; cached_metrics := null;
        breaches := 0; firings := 0;
    end;

    procedure guard is
    begin
        if not active or a.app_id <> nvl(to_number(sys_context('APEX$SESSION','APP_ID')),-1)
           or a.learner <> nvl(sys_context('APEX$SESSION','APP_USER'),chr(0)) then
            raise_application_error(-20101,'No active investigation in this authenticated app session.');
        end if;
        calls := calls + 1;
        if calls > 12 then raise_application_error(-20102,'Tool-call limit reached.'); end if;
    end;

    function seen(label varchar2, payload clob) return clob is
    begin
        trace := trace || to_char(calls) || '. ' || label || chr(10) || payload || chr(10) || chr(10);
        return payload;
    end;

    function utc(t timestamp) return varchar2 is
    begin
        return to_char(t,'YYYY-MM-DD"T"HH24:MI:SS"Z"');
    end;

    function resource_info return clob is
        data clob;
    begin
        guard;
        begin
            select json_object('source' value 'Resource Analytics / COMPUTE_WINGMATE_OVERLAY_V',
                'vm' value v.instance_id, 'name' value v.instance_name, 'shape' value v.shape returning clob)
                into data from compute_wingmate_overlay_v v where v.instance_id=a.vm_id;
        exception when no_data_found then
            data := '{"status":"No inventory row. Do not infer VM properties."}';
        end;
        resource_seen := true;
        return seen('RESOURCE',data);
    end;

    function cpu_points return clob is
        resp dbms_cloud_types.resp;
        definition json_object_t;
        payload varchar2(4000);
        raw_result clob;
        body_blob blob;
        comp varchar2(255);
        host varchar2(256);
        points clob;
        streams number;
    begin
        -- Never accept a URL, compartment, OCID or query from the model.
        if not regexp_like(a.region,'^[a-z]{2}-[a-z0-9-]+-[0-9]+$','c')
           or not regexp_like(a.alarm_id,'^ocid1\.alarm\.oc1\.[a-z0-9.-]+$','c')
           or not regexp_like(a.vm_id,'^ocid1\.instance\.oc1\.[a-z0-9.-]+$','c') then
            raise_application_error(-20103,'Invalid registration. Refresh in Lab 2.');
        end if;
        host := 'https://telemetry.'||a.region||'.oraclecloud.com/20180401/';
        resp := dbms_cloud.send_request(credential_name=>'WINGMATE_OCI_CRED',
            uri=>host||'alarms/'||a.alarm_id, method=>dbms_cloud.method_get);
        if dbms_cloud.get_response_status_code(resp) <> 200 then raise_application_error(-20104,'GetAlarm failed'); end if;
        definition := json_object_t.parse(dbms_cloud.get_response_text(resp));
        definition.on_error(1);
        comp := definition.get_string('metricCompartmentId');
        if comp is null or not regexp_like(comp,'^ocid1\.(compartment|tenancy)\.oc1\.[a-z0-9.-]+$','c')
           or nvl(definition.get_string('id'),'!') <> a.alarm_id
           or nvl(definition.get_string('namespace'),'!') <> 'oci_computeagent'
           or nvl(regexp_replace(definition.get_string('query'),'[[:space:]]',''),'!') <>
              'CpuUtilization[1m]{resourceId="'||a.vm_id||'"}.mean()>50' then
            raise_application_error(-20105,'Alarm definition changed. Refresh in Lab 2.');
        end if;
        select json_object('namespace' value 'oci_computeagent', 'resolution' value '1m',
            'query' value 'CpuUtilization[1m]{resourceId="'||a.vm_id||'"}.mean()',
            'startTime' value to_char(t0,'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
            'endTime' value to_char(t0+interval '20' minute,'YYYY-MM-DD"T"HH24:MI:SS"Z"'))
            into payload from dual;
        select to_blob(utl_raw.cast_to_raw(payload)) into body_blob from dual;
        resp := dbms_cloud.send_request(credential_name=>'WINGMATE_OCI_CRED',
            uri=>host||'metrics/actions/summarizeMetricsData?compartmentId='||comp,
            method=>dbms_cloud.method_post, headers=>'{"Content-Type":"application/json"}', body=>body_blob);
        if dbms_cloud.get_response_status_code(resp) <> 200 then raise_application_error(-20106,'Metric query failed'); end if;
        raw_result := dbms_cloud.get_response_text(resp);
        select count(*) into streams from json_table(raw_result,'$[*]' columns (
            id varchar2(255) path '$.dimensions.resourceId')) s where s.id=a.vm_id;
        if streams > 1 then return '{"status":"Ambiguous CPU streams; compare in Metrics Explorer."}'; end if;
        select json_arrayagg(json_object('utc' value j.ts,'meanPct' value j.val)
                   order by j.ts returning clob)
          into points from json_table(raw_result,'$[*]' columns (
             id varchar2(255) path '$.dimensions.resourceId',
             nested path '$.aggregatedDatapoints[*]' columns
             (ts varchar2(64) path '$.timestamp', val number path '$.value'))) j
          where j.id=a.vm_id and j.val between 0 and 100
            and sys_extract_utc(to_utc_timestamp_tz(j.ts)) >= t0
            and sys_extract_utc(to_utc_timestamp_tz(j.ts)) < t0 + interval '20' minute;
        return nvl(points,to_clob('[]'));
    exception when others then
        return to_clob('{"status":"Metric evidence unavailable. Check alarm, IAM, region and ADB access.","code":')||
               to_char(sqlcode)||'}';
    end;

    function monitoring_info return clob is
        transitions clob;
        data clob;
        cpu clob;
        start_txt varchar2(32); end_txt varchar2(32);
    begin
        guard;
        if cached_metrics is null then
            select json_arrayagg(json_object('utc' value h.ts,'reported' value h.reported,
                       'summary' value substr(h.msg,1,300)) order by h.ts returning clob)
              into transitions from (
                select coalesce(j.triggered,j.reported) ts,j.reported,j.msg
                from json_table(a.history,'$.entries[*]' columns (
                   triggered varchar2(64) path '$.timestampTriggered', reported varchar2(64) path '$.timestamp',
                   msg varchar2(4000) path '$.summary')) j) h
              where sys_extract_utc(to_utc_timestamp_tz(h.ts)) >= t0
                and sys_extract_utc(to_utc_timestamp_tz(h.ts)) < t0 + interval '20' minute;
            cpu := cpu_points();
            select count(*) into breaches from json_table(cpu,'$[*]' columns
                (pct number path '$.meanPct')) where pct > 50;
            select count(*) into firings from json_table(transitions,'$[*]' columns
                (msg varchar2(300) path '$.summary'))
                where regexp_like(msg,'OK[ _-]+TO[ _-]+FIRING','i');
            start_txt := utc(t0); end_txt := utc(t0+interval '20' minute);
            select json_object('source' value 'Lab 2 GetAlarmHistory snapshot + OCI Monitoring one-minute means',
               'alarm' value a.alarm_id,'vm' value a.vm_id,'region' value a.region,'rule' value a.alarm_query,
               'thresholdPercent' value 50,'pendingDuration' value 'PT1M',
               'windowStartUTC' value start_txt,'windowEndExclusiveUTC' value end_txt,
               'historySyncedUTC' value to_char(a.synced_utc,'YYYY-MM-DD"T"HH24:MI:SS"Z"'),
               'transitions' value nvl(transitions,to_clob('[]')) format json,
               'cpu' value cpu format json returning clob) into data from dual;
            cached_metrics := data;
        end if;
        monitor_seen := true;
        return seen('MONITORING',cached_metrics);
    end;

    function runbook_info return clob is
    begin
        guard;
        return seen('RUNBOOK',to_clob('Lab CPU runbook v1 (guidance only): compare one-minute means to 50%, then check for a firing transition. Missing samples are unknown. Confirm process identity with separate host evidence. An OK transition alone does not prove recovery.'));
    end;

    procedure open_case(p_alarm varchar2,p_start varchar2) is
    begin
        reset_case;
        -- Only this lookup establishes scope. No user or app ID comes from a page item.
        select * into a from wm_lab2_alarms
         where app_id=to_number(sys_context('APEX$SESSION','APP_ID'))
           and learner=sys_context('APEX$SESSION','APP_USER') and alarm_id=trim(p_alarm)
           and lower(learner) not in ('nobody','apex_public_user');
        if p_start is null or not regexp_like(p_start,'^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$') then
            raise_application_error(-20108,'Use UTC YYYY-MM-DD HH24:MI.'); end if;
        t0 := to_timestamp(p_start,'FXYYYY-MM-DD HH24:MI');
        if t0 > sys_extract_utc(systimestamp) then raise_application_error(-20109,'Start must not be in the future.'); end if;
        active := true;
    end;

    procedure capture_snapshot(p_alarm varchar2,p_start varchar2,p_snapshot out clob) is
    begin
        open_case(p_alarm,p_start);
        p_snapshot := monitoring_info();
        reset_case;
    exception when others then reset_case; raise;
    end;

    procedure ask(p_alarm varchar2,p_start varchar2,p_question varchar2,p_answer out clob,p_evidence out clob) is
        conv varchar2(128);
        opts varchar2(4000);
    begin
        open_case(p_alarm,p_start);
        if trim(p_question) is null or length(p_question)>500 then raise_application_error(-20107,'Enter a question of 1 to 500 characters.'); end if;
        conv := dbms_cloud_ai.create_conversation();
        select json_object('conversation_id' value conv) into opts from dual;
        p_answer := dbms_cloud_ai_agent.run_team(team_name=>'WM3_CASE_TEAM',user_prompt=>p_question,params=>opts);
        if not resource_seen or not monitor_seen or p_answer is null then
            p_answer := 'Incomplete investigation: no supported answer. Inspect the tool evidence and retry.';
        elsif breaches=0 or firings=0 then
            p_answer := 'Cannot independently verify why this alarm fired in the selected window. '||
                'One-minute CPU means above 50%: '||breaches||
                '; matching OK-to-Firing transitions: '||firings||
                '. Inspect MONITORING for missing data, access errors, or a different transition summary.';
        end if;
        p_evidence := nvl(trace,to_clob('No tool returned evidence.'));
        reset_case;
    exception
        when no_data_found then reset_case; raise_application_error(-20110,'No matching registration for this app and signed-in user.');
        when others then reset_case; raise;
    end;
end;
/
