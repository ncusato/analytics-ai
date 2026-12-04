-- Reserve these WM5 names for the workshop. Reinstalling replaces only this dedicated team.
create or replace function wm5_visible return clob authid definer is
begin return wm5_recovery.evidence(); end;
/
begin
    dbms_cloud_ai_agent.drop_team('WM5_TEAM',force=>true);
    dbms_cloud_ai_agent.drop_task('WM5_TASK',force=>true);
    dbms_cloud_ai_agent.drop_agent('WM5_AGENT',force=>true);
    dbms_cloud_ai_agent.drop_tool('WM5_VISIBLE',force=>true);
    dbms_cloud_ai_agent.create_tool('WM5_VISIBLE',attributes=>
        '{"instruction":"Read the only available incident evidence. No inputs.","function":"WM5_VISIBLE"}');
    dbms_cloud_ai_agent.create_agent('WM5_AGENT',attributes=>
        '{"profile_name":"WINGMATE_COMPUTE","role":"Evaluate the visible case only. Never infer missing telemetry.","enable_human_tool":false}');
    dbms_cloud_ai_agent.create_task('WM5_TASK',attributes=>
        '{"instruction":"Answer {query}. Call WM5_VISIBLE. Return just one token. INCONCLUSIVE unless exactly one FIRE precedes one CLEAR with no other transitions. Otherwise CLEARED_ONLY unless all recovery conditions hold: at least one CPU mean above 50 before stop and clear; no conflicting duplicate minutes; the last two measured means are each strictly below 50, exactly one minute apart, and both at least one minute after the later of stopUTC and CLEAR. If all conditions hold return CONFIRMED. No prose.","tools":["WM5_VISIBLE"]}');
    dbms_cloud_ai_agent.create_team('WM5_TEAM',attributes=>
        '{"agents":[{"name":"WM5_AGENT","task":"WM5_TASK"}],"process":"sequential"}');
end;
/
