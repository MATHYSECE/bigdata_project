-- Every accident must involve at least one road user
select c.num_acc
from {{ ref('stg_caract') }} c
left join {{ ref('stg_usagers') }} u using (num_acc)
where u.num_acc is null
