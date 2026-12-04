select seq_id as line_no, c001 as section, c002 as output_text
from apex_collections
where collection_name='WM3_LAST_CASE'
order by seq_id
