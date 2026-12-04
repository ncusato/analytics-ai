-- APEX Execute Code page process; use your Lab 2 page number in all three binds.
declare
    ans clob;
    ev clob;
    procedure display_text(section varchar2, msg clob) is
        pos pls_integer := 1;
        frag varchar2(4000);
    begin
        while pos <= dbms_lob.getlength(msg) loop
            frag := dbms_lob.substr(msg,800,pos);
            apex_collection.add_member(p_collection_name=>'WM3_LAST_CASE',
                p_c001=>section,p_c002=>frag);
            pos := pos + length(frag);
        end loop;
    end;
begin
    apex_collection.create_or_truncate_collection('WM3_LAST_CASE');
    wm3_case.ask(:P42_ALARM_OCID,:P42_WINDOW_UTC,:P42_QUESTION,ans,ev);
    display_text('Answer',ans);
    display_text('Tool evidence',ev);
exception when others then
    apex_collection.create_or_truncate_collection('WM3_LAST_CASE');
    apex_collection.add_member(p_collection_name=>'WM3_LAST_CASE',p_c001=>'Run failed',
        p_c002=>'No brief for this run. Error '||to_char(sqlcode)||
        '. Check your inputs, Lab 2 registration and Agent setup.');
end;
