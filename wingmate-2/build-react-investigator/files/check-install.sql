-- Run as WINGMATE in SQL Scripts. These tests do not invoke the model or call OCI.
declare
    n number;
    result clob;
begin
    select count(*) into n from user_objects
     where status='VALID' and ((object_name='WM3_CASE' and object_type in ('PACKAGE','PACKAGE BODY'))
        or (object_name in ('WM3_RESOURCE','WM3_MONITORING','WM3_RUNBOOK') and object_type='FUNCTION'));
    if n <> 5 then raise_application_error(-20120,'Invalid or missing Lab 3 program; inspect USER_ERRORS.'); end if;
    begin
        result := wm3_monitoring();
        raise_application_error(-20121,'Unscoped monitoring tool unexpectedly succeeded.');
    exception when others then if sqlcode <> -20101 then raise; end if; end;
    begin
        result := wm3_resource();
        raise_application_error(-20121,'Unscoped resource tool unexpectedly succeeded.');
    exception when others then if sqlcode <> -20101 then raise; end if; end;
    begin
        result := wm3_runbook();
        raise_application_error(-20121,'Unscoped runbook tool unexpectedly succeeded.');
    exception when others then if sqlcode <> -20101 then raise; end if; end;
end;
/
