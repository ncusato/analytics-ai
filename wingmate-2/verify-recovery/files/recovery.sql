-- Install as WINGMATE after the current WM3_CASE. No permanent tables or cloud changes.
create or replace package wm5_recovery authid definer as
    function project_case(snap clob, stop_utc timestamp, masked boolean) return clob;
    function verdict(doc clob) return varchar2;
    function evidence return clob;
    procedure run_test(mode_name varchar2, alarm varchar2, window_start varchar2, stop_input varchar2);
    procedure clear_test;
end;
/
create or replace package body wm5_recovery as
    cache_name constant varchar2(30):='WM5_CAPTURE';
    result_name constant varchar2(30):='WM5_RESULTS';
    question constant varchar2(120):='Did CPU recover after the lab workload stopped?';
    visible_doc clob;
    caller_session varchar2(255);
    used boolean:=false;
    function iso(t timestamp) return varchar2 is
    begin return to_char(t,'YYYY-MM-DD"T"HH24:MI:SS.FF6"Z"'); end;

    -- Allowlist fields. Never pass through raw history messages, collector summaries,
    -- prior answers, or the complete snapshot as an alternative model input.
    function project_case(snap clob, stop_utc timestamp, masked boolean) return clob is
        src json_object_t:=json_object_t.parse(snap);
        doc json_object_t:=json_object_t(); pts json_array_t:=json_array_t(); events json_array_t:=json_array_t();
        item json_object_t; kind varchar2(20); lo timestamp; hi timestamp;
    begin
        select sys_extract_utc(to_utc_timestamp_tz(json_value(snap,'$.windowStartUTC'))),
               sys_extract_utc(to_utc_timestamp_tz(json_value(snap,'$.windowEndExclusiveUTC')))
          into lo,hi from dual;
        if stop_utc is null or lo is null or hi is null or stop_utc<lo or stop_utc>=hi then
            raise_application_error(-20501,'STOP UTC must fall within the selected Lab 3 window.');
        end if;
        doc.put('alarm',src.get_string('alarm')); doc.put('vm',src.get_string('vm'));
        doc.put('region',src.get_string('region')); doc.put('thresholdPercent',50);
        doc.put('windowStartUTC',iso(lo)); doc.put('windowEndExclusiveUTC',iso(hi));
        doc.put('historySyncedUTC',src.get_string('historySyncedUTC')); doc.put('stopUTC',iso(stop_utc));
        for h in (select sys_extract_utc(to_utc_timestamp_tz(j.ts)) t,j.msg
                    from json_table(snap,'$.transitions[*]' columns
                        (ts varchar2(64) path '$.utc',msg varchar2(300) path '$.summary')) j order by 1) loop
            if h.t>=lo and h.t<hi then
                kind:=case when regexp_like(h.msg,'RESET','i') then 'RESET'
                           when regexp_like(h.msg,'FIRING[ _-]+TO[ _-]+OK','i') then 'CLEAR'
                           when regexp_like(h.msg,'OK[ _-]+TO[ _-]+FIRING','i') then 'FIRE'
                           else 'OTHER' end;
                item:=json_object_t(); item.put('utc',iso(h.t)); item.put('kind',kind); events.append(item);
            end if;
        end loop;
        for p in (select sys_extract_utc(to_utc_timestamp_tz(j.ts)) t,j.pct
                    from json_table(snap,'$.cpu[*]' columns
                        (ts varchar2(64) path '$.utc',pct number path '$.meanPct')) j order by 1) loop
            if p.t>=lo and p.t<hi and p.pct between 0 and 100 and extract(second from p.t)=0
               and (not masked or p.t<stop_utc) then
                item:=json_object_t(); item.put('utc',iso(p.t)); item.put('meanPct',p.pct); pts.append(item);
            end if;
        end loop;
        doc.put('transitions',events); doc.put('cpuMinutes',pts);
        return doc.to_clob();
    end;

    -- This is also the cap on what the UI can claim. Grade only the visible projection.
    function verdict(doc clob) return varchar2 is
        fires number; clears number; other number; ft timestamp; ct timestamp; st timestamp;
        breach number; pairs number; conflicts number;
    begin
        select count(case when kind='FIRE' then 1 end),count(case when kind='CLEAR' then 1 end),
               count(case when kind not in ('FIRE','CLEAR') then 1 end),
               min(case when kind='FIRE' then sys_extract_utc(to_utc_timestamp_tz(ts)) end),
               min(case when kind='CLEAR' then sys_extract_utc(to_utc_timestamp_tz(ts)) end)
          into fires,clears,other,ft,ct from json_table(doc,'$.transitions[*]' columns
                (kind varchar2(20) path '$.kind',ts varchar2(64) path '$.utc'));
        if fires<>1 or clears<>1 or other<>0 or ct<=ft then return 'INCONCLUSIVE'; end if;
        select sys_extract_utc(to_utc_timestamp_tz(json_value(doc,'$.stopUTC'))) into st from dual;
        with readings as (
            select sys_extract_utc(to_utc_timestamp_tz(ts)) t,pct from json_table(doc,'$.cpuMinutes[*]'
                columns (ts varchar2(64) path '$.utc',pct number path '$.meanPct'))
        ), minutes as (
            select t,min(pct) low,max(pct) high from readings group by t
        ), ranked as (
            select m.*, row_number() over(order by t desc) rn,lag(t) over(order by t) prev_t,
                   lag(high) over(order by t) prev_high from minutes m
        )
        select count(case when high>50 and t<ct and t<st then 1 end),
               count(case when rn=1 and high<50 and prev_high<50 and t=prev_t+interval '1' minute
                         and prev_t>=greatest(st,ct)+interval '1' minute then 1 end),
               count(case when low<>high then 1 end)
          into breach,pairs,conflicts from ranked;
        if breach>0 and pairs=1 and conflicts=0 then return 'CONFIRMED'; end if;
        return 'CLEARED_ONLY';
    end;

    function evidence return clob is
    begin
        if visible_doc is null or caller_session is null or
           caller_session<>nvl(sys_context('APEX$SESSION','APP_SESSION'),'-') then
            raise_application_error(-20502,'No active recovery test.');
        end if;
        used:=true; return visible_doc;
    end;
    procedure clear_test is
    begin
        visible_doc:=null; caller_session:=null; used:=false;
        apex_collection.create_or_truncate_collection(cache_name);
        apex_collection.create_or_truncate_collection(result_name);
    end;
    procedure run_test(mode_name varchar2, alarm varchar2, window_start varchar2, stop_input varchar2) is
        snap clob; doc clob; ans clob; token varchar2(40); expected varchar2(20);
        st timestamp; conv varchar2(128); opts varchar2(4000); sid varchar2(32); n number;
        who varchar2(255):=sys_context('APEX$SESSION','APP_USER');
        app number:=to_number(sys_context('APEX$SESSION','APP_ID'));
        function token_of(v clob) return varchar2 is
            tok varchar2(40);
        begin
            if dbms_lob.getlength(v)<=40 then tok:=upper(trim(dbms_lob.substr(v,40,1))); end if;
            if tok in ('CONFIRMED','CLEARED_ONLY','INCONCLUSIVE') then return tok; end if;
            return 'INVALID';
        end;
        procedure emit(label varchar2, msg clob) is
            pos pls_integer:=1; chunk varchar2(4000);
        begin
            while pos<=dbms_lob.getlength(msg) loop
                chunk:=dbms_lob.substr(msg,800,pos);
                apex_collection.add_member(p_collection_name=>result_name,p_c001=>mode_name,p_c002=>sid,
                    p_c003=>label,p_c004=>chunk);
                pos:=pos+length(chunk);
            end loop;
        end;
    begin
        if mode_name is null or mode_name not in ('FULL','MASKED') or app is null or who is null
           or lower(who) in ('nobody','apex_public_user') then raise_application_error(-20503,'Sign in to the lab app.'); end if;
        select count(*) into n from wm_lab2_alarms r
            where r.alarm_id=trim(alarm) and r.app_id=app and r.learner=who;
        if n<>1 then raise_application_error(-20504,'Registration does not belong to this app and learner.'); end if;
        st:=to_timestamp(stop_input,'FXYYYY-MM-DD HH24:MI:SS');
        if mode_name='FULL' then
            clear_test;
            if to_timestamp(window_start,'FXYYYY-MM-DD HH24:MI')+interval '20' minute>sys_extract_utc(systimestamp) then
                raise_application_error(-20505,'Wait until the complete incident window has elapsed.');
            end if;
            wm3_case.capture_snapshot(trim(alarm),window_start,snap);
            sid:=rawtohex(sys_guid());
            apex_collection.add_member(p_collection_name=>cache_name,p_c001=>trim(alarm),p_c002=>window_start,
                p_c003=>stop_input,p_c004=>who,p_c005=>sid,p_clob001=>snap);
        else
            select clob001,c005 into snap,sid from apex_collections where collection_name=cache_name
              and c001=trim(alarm) and c002=window_start and c003=stop_input and c004=who;
            apex_collection.delete_members(p_collection_name=>result_name,p_attr_number=>1,p_attr_value=>'MASKED');
        end if;
        doc:=project_case(snap,st,mode_name='MASKED'); expected:=verdict(doc);
        caller_session:=sys_context('APEX$SESSION','APP_SESSION'); visible_doc:=doc; used:=false;
        conv:=dbms_cloud_ai.create_conversation();
        select json_object('conversation_id' value conv) into opts from dual;
        ans:=dbms_cloud_ai_agent.run_team(team_name=>'WM5_TEAM',user_prompt=>question,params=>opts);
        token:=token_of(ans);
        emit('Question',question);
        emit('Wingmate finding',case expected when 'CONFIRMED' then 'CPU recovery supported at the last two observed minutes.'
            when 'CLEARED_ONLY' then 'Alarm cleared; CPU recovery cannot be independently confirmed.'
            else 'Cannot establish one unambiguous firing followed by clearance in this window.' end);
        emit('Agent check',case when used and token=expected then 'PASS: '||token
            else 'FAIL: agent returned '||token||'; evidence requires '||expected||
                 case when not used then '; no evidence tool call' end end);
        emit('Visible evidence',doc);
        visible_doc:=null; caller_session:=null; used:=false;
    exception when others then visible_doc:=null; caller_session:=null; used:=false; raise;
    end;
end;
/
