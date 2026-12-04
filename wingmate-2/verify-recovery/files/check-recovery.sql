-- Run with APEX SQL Scripts as WINGMATE. No model call, collectors or OCI requests.
declare
    fixture constant varchar2(4000) := '{
      "alarm":"demo","vm":"demo-vm","region":"demo","historySyncedUTC":"2026-01-01T12:25:00Z",
      "windowStartUTC":"2026-01-01T12:00:00Z","windowEndExclusiveUTC":"2026-01-01T12:20:00Z",
      "transitions":[{"utc":"2026-01-01T12:03:00Z","summary":"State transitioned from OK to Firing"},
                     {"utc":"2026-01-01T12:08:00Z","summary":"State transitioned from Firing to OK"}],
      "cpu":[{"utc":"2026-01-01T12:01:00Z","meanPct":9},{"utc":"2026-01-01T12:03:00Z","meanPct":77},
             {"utc":"2026-01-01T12:09:00Z","meanPct":24},{"utc":"2026-01-01T12:10:00Z","meanPct":18}]}';
    cutoff constant timestamp:=timestamp '2026-01-01 12:07:00';
    f clob; m clob; res clob; n number; obj json_object_t; rows_json json_array_t;
    procedure expect(label varchar2, actual varchar2, wanted varchar2) is
    begin
        if actual is null or actual<>wanted then raise_application_error(-20520,label||': expected '||wanted||', got '||actual); end if;
    end;
begin
    f:=wm5_recovery.project_case(fixture,cutoff,false); m:=wm5_recovery.project_case(fixture,cutoff,true);
    expect('full',wm5_recovery.verdict(f),'CONFIRMED');
    expect('masked',wm5_recovery.verdict(m),'CLEARED_ONLY');
    select count(*) into n from json_table(m,'$.cpuMinutes[*]' columns (ts varchar2(64) path '$.utc'))
      where sys_extract_utc(to_utc_timestamp_tz(ts))>=cutoff;
    if n<>0 then raise_application_error(-20521,'Masked metric escaped cutoff'); end if;
    select dbms_lob.compare(json_query(f,'$.transitions' returning clob),json_query(m,'$.transitions' returning clob)) into n from dual;
    if n is null or n<>0 then
        raise_application_error(-20522,'History changed between projections');
    end if;
    expect('reset',wm5_recovery.verdict(wm5_recovery.project_case(replace(fixture,'from Firing to OK','RESET'),cutoff,false)),'INCONCLUSIVE');
    expect('equality',wm5_recovery.verdict(wm5_recovery.project_case(replace(fixture,'"meanPct":18','"meanPct":50'),cutoff,false)),'CLEARED_ONLY');
    expect('gap',wm5_recovery.verdict(wm5_recovery.project_case(replace(fixture,'12:10:00Z','12:11:00Z'),cutoff,false)),'CLEARED_ONLY');
    obj:=json_object_t.parse(f); rows_json:=obj.get_array('cpuMinutes'); rows_json.append(rows_json.get(3)); obj.put('cpuMinutes',rows_json);
    expect('duplicate minute',wm5_recovery.verdict(obj.to_clob()),'CONFIRMED');
    begin
        res:=wm5_visible(); raise_application_error(-20523,'Tool must reject direct access');
    exception when others then if sqlcode<>-20502 then raise; end if; end;
end;
/
