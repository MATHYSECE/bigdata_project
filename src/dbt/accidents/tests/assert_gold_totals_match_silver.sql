-- The overall number of people killed in the gold table must equal the number of users with gravite = 2
-- (only for accidents with a known zone)
with gold as (
    select nb_tues from {{ ref('gold_gravite_dep_zone') }} where dep = 'ALL' and zone = 'ALL'
),

silver as (
    select count(*) as nb_tues
    from {{ ref('stg_usagers') }} u
    join {{ ref('stg_caract') }} c using (num_acc)
    where u.gravite = 2 and c.zone is not null
)

select gold.nb_tues as gold_tues, silver.nb_tues as silver_tues
from gold, silver
where gold.nb_tues <> silver.nb_tues
