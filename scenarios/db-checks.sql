-- Run inside `make db-shell`:  \i scenarios/db-checks.sql
\echo '--- 1. Extensions (expect: vector, pg_trgm)'
SELECT extname, extversion FROM pg_extension WHERE extname IN ('vector', 'pg_trgm');

\echo '--- 2. Banks'
SELECT * FROM banks LIMIT 10;

\echo '--- 3. Documents per bank (preload adds 10 to gdg-demo)'
SELECT bank_id, count(*) AS documents FROM documents GROUP BY bank_id;

\echo '--- 4. Extracted facts per bank'
SELECT bank_id, count(*) AS facts FROM memory_units GROUP BY bank_id;

\echo '--- 5. Latest 5 facts (column names may differ by Hindsight version: use \d memory_units)'
SELECT * FROM memory_units ORDER BY 1 DESC LIMIT 5;
