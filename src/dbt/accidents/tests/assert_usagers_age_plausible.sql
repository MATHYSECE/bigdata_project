{{ config(severity='warn') }}
-- Birth years giving an age above 100 or a birth after the accident are probably entry errors
select id_usager, annee_naissance, age
from {{ ref('stg_usagers') }}
where age > 100 or age < 0
