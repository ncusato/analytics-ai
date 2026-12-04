select c001 as data_source,c002 as vm_role,c004 as vm_name,c005 as finding,
       n001 as observed_minutes,n002 as minutes_above_50,n003 as peak_mean_pct,
       c006 as peak_utc,c007 as first_breach_utc,c003 as vm_id,
       c008 as start_utc,c009 as end_utc_exclusive,c010 as comparison_scope,c011 as error_detail
from apex_collections
where collection_name='WM4_PEERS'
order by seq_id
