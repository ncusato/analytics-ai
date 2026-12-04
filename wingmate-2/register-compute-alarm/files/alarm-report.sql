select a.alarm_name, a.region, a.vm_id, a.alarm_id, a.alarm_query,
       to_char(a.synced_utc,'YYYY-MM-DD HH24:MI:SS') as last_sync_utc,
       h.trigger_time, h.event_time, h.summary as transition_summary
from wm_lab2_alarms a
left join json_table(a.history, '$.entries[*]' columns (
    trigger_time varchar2(64) path '$.timestampTriggered',
    event_time varchar2(64) path '$.timestamp',
    summary varchar2(4000) path '$.summary'
)) h on 1=1
where a.app_id = :APP_ID and a.learner = :APP_USER
order by a.synced_utc desc, h.event_time desc nulls last
