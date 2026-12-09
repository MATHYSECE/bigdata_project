-- One row per accident, enriched with its location and the number of victims by severity
with usagers as (
    select
        num_acc,
        count(*) as nb_usagers,
        count(*) filter (where gravite = 2) as nb_tues,
        count(*) filter (where gravite = 3) as nb_hospitalises,
        count(*) filter (where gravite = 4) as nb_blesses_legers
    from {{ ref('stg_usagers') }}
    group by num_acc
),

vehicules as (
    select num_acc, count(*) as nb_vehicules
    from {{ ref('stg_vehicules') }}
    group by num_acc
)

select
    c.num_acc,
    c.date_accident,
    c.heure,
    c.dep,
    c.code_commune,
    c.zone,
    c.luminosite,
    c.conditions_atmo,
    c.latitude,
    c.longitude,
    l.categorie_route,
    l.vitesse_max,
    coalesce(v.nb_vehicules, 0) as nb_vehicules,
    coalesce(u.nb_usagers, 0) as nb_usagers,
    coalesce(u.nb_tues, 0) as nb_tues,
    coalesce(u.nb_hospitalises, 0) as nb_hospitalises,
    coalesce(u.nb_blesses_legers, 0) as nb_blesses_legers,
    -- Serious accident: at least one person killed or hospitalised
    coalesce(u.nb_tues + u.nb_hospitalises, 0) > 0 as est_grave
from {{ ref('stg_caract') }} c
left join {{ ref('stg_lieux') }} l using (num_acc)
left join vehicules v using (num_acc)
left join usagers u using (num_acc)
