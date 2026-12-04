select c001 as test_mode,c002 as capture_id,c003 as section,c004 as result_text
from apex_collections where collection_name='WM5_RESULTS'
order by seq_id
