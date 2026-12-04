-- APEX Execute Code, conditional on COMPARE_PEERS. Replace 42 with your page number.
begin
    wm4_peers.compare_live(:P42_ALARM_OCID,:P42_WINDOW_UTC);
exception when others then
    apex_collection.create_or_truncate_collection('WM4_PEERS');
    apex_collection.add_member(p_collection_name=>'WM4_PEERS',p_c001=>'LIVE',
        p_c005=>'RUN FAILED',p_c011=>'Error '||sqlcode||'. Check registration, window, inventory and access.');
end;
