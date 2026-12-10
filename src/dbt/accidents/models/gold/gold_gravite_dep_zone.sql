-- Answer to the research question: are accidents outside built-up areas more serious, in each department?
-- 'ALL' rows give the totals per department, per zone, and overall.
select
    coalesce(dep, 'ALL') as dep,
    coalesce(zone, 'ALL') as zone,
    count(*) as nb_accidents,
    sum(nb_usagers) as nb_usagers,
    sum(nb_tues) as nb_tues,
    sum(nb_hospitalises) as nb_hospitalises,
    count(*) filter (where est_grave) as nb_accidents_graves,
    round(100.0 * count(*) filter (where est_grave) / count(*), 2) as pct_accidents_graves,
    round(100.0 * sum(nb_tues) / count(*), 2) as tues_pour_100_accidents
from {{ ref('gold_accidents') }}
where zone is not null
group by grouping sets ((dep, zone), (dep), (zone), ())
order by dep, zone
