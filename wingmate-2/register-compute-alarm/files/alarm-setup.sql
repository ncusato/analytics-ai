-- Run once in the WINGMATE schema (APEX SQL Scripts).
-- Reinstalling keeps registrations. Do not use in an existing shared production schema.
declare
    n number;
begin
    select count(*) into n from user_tables where table_name = 'WM_LAB2_ALARMS';
    if n = 0 then
        execute immediate 'create table wm_lab2_alarms (
            app_id number not null, learner varchar2(255 char) not null,
            alarm_id varchar2(255 char) not null, vm_id varchar2(255 char) not null,
            region varchar2(63 char) not null, alarm_name varchar2(255 char) not null,
            alarm_query varchar2(2048 char) not null, history clob not null,
            synced_utc timestamp not null,
            constraint wm_lab2_alarm_pk primary key(app_id,learner,alarm_id),
            constraint wm_lab2_history_json check(history is json))';
    end if;
end;
/

create or replace procedure wm_lab2_sync (
    p_region varchar2, p_vm varchar2, p_alarm varchar2
) authid definer as
    rg varchar2(4000) := trim(p_region);
    vm varchar2(4000) := trim(p_vm);
    aid varchar2(4000) := trim(p_alarm);
    app number := to_number(sys_context('APEX$SESSION','APP_ID'));
    who varchar2(255) := sys_context('APEX$SESSION','APP_USER');
    url varchar2(2000);
    defn json_object_t;
    hist json_object_t;
    hist_text clob;
    q varchar2(2048);
    nm varchar2(255);
    n number;
    function read_json(u varchar2) return clob is
        resp dbms_cloud_types.resp;
    begin
        resp := dbms_cloud.send_request(credential_name => 'WINGMATE_OCI_CRED',
                                        uri => u, method => dbms_cloud.method_get);
        if dbms_cloud.get_response_status_code(resp) <> 200 then
            raise_application_error(-20042,'Monitoring GET failed: HTTP '||
                dbms_cloud.get_response_status_code(resp));
        end if;
        return dbms_cloud.get_response_text(resp);
    end;
begin
    if app is null or who is null or lower(who) in ('nobody','apex_public_user') then
        raise_application_error(-20040,'Sign in to the lab app.');
    end if;
    if rg is null or length(rg)>63 or not regexp_like(rg,'^[a-z]{2}-[a-z0-9-]+-[0-9]+$','c')
       or vm is null or length(vm)>255 or not regexp_like(vm,'^ocid1\.instance\.oc1\.[a-z0-9.-]+$','c')
       or aid is null or length(aid)>255 or not regexp_like(aid,'^ocid1\.alarm\.oc1\.[a-z0-9.-]+$','c') then
        raise_application_error(-20041,'Enter a commercial region name and the two OC1 OCIDs.');
    end if;
    select count(*) into n from compute_wingmate_overlay_v where instance_id = vm;
    if n = 0 then raise_application_error(-20043,'VM missing from Lab 1 inventory.'); end if;
    url := 'https://telemetry.'||rg||'.oraclecloud.com/20180401/alarms/'||aid;
    defn := json_object_t.parse(read_json(url));
    defn.on_error(1);
    q := defn.get_string('query');
    nm := defn.get_string('displayName');
    if nvl(defn.get_string('id'),'!') <> aid
       or nvl(defn.get_string('namespace'),'!') <> 'oci_computeagent'
       or nvl(regexp_replace(q,'[[:space:]]',''),'!') <>
          'CpuUtilization[1m]{resourceId="'||vm||'"}.mean()>50'
       or nvl(defn.get_string('pendingDuration'),'!') not in ('PT1M','PT60S')
       or nvl(defn.get_string('severity'),'!') <> 'WARNING' then
        raise_application_error(-20044,'Alarm does not match the enabled single-VM lab rule.');
    end if;
    if defn.get_boolean('isEnabled') then null;
    else raise_application_error(-20044,'Enable the alarm before registration.'); end if;
    hist_text := read_json(url||'/history?alarmHistorytype=STATE_TRANSITION_HISTORY');
    hist := json_object_t.parse(hist_text);
    hist.on_error(1);
    if nvl(hist.get_string('alarmId'),'!') <> aid or not hist.has('entries') then
        raise_application_error(-20045,'Unexpected alarm history response.');
    end if;
    merge into wm_lab2_alarms a
    using (select app app_id, who learner, aid alarm_id from dual) k
    on (a.app_id=k.app_id and a.learner=k.learner and a.alarm_id=k.alarm_id)
    when matched then update set vm_id=vm, region=rg, alarm_name=nm,
        alarm_query=q, history=hist_text, synced_utc=sys_extract_utc(systimestamp)
    when not matched then insert (app_id,learner,alarm_id,vm_id,region,alarm_name,alarm_query,history,synced_utc)
        values (app,who,aid,vm,rg,nm,q,hist_text,sys_extract_utc(systimestamp));
end;
/
