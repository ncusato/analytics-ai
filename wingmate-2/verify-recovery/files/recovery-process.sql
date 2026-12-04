-- One APEX Execute Code process. Condition: Request Is Contained in Value;
-- list WM5_FULL,WM5_MASK,WM5_CLEAR. Replace 42 with the Lab 2 page number.
begin
    case apex_application.g_request
    when 'WM5_FULL' then wm5_recovery.run_test('FULL',:P42_ALARM_OCID,:P42_WINDOW_UTC,:P42_STOP_UTC);
    when 'WM5_MASK' then wm5_recovery.run_test('MASKED',:P42_ALARM_OCID,:P42_WINDOW_UTC,:P42_STOP_UTC);
    when 'WM5_CLEAR' then wm5_recovery.clear_test;
    else null;
    end case;
exception when others then
    wm5_recovery.clear_test;
    apex_collection.add_member(p_collection_name=>'WM5_RESULTS',p_c003=>'Run failed',
        p_c004=>'No current comparison. Error '||sqlcode||'. Check inputs, registration and installation; start with Full.');
end;
