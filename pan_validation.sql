--- PAN Number Validation using SQL ---

-- Create the stage table to store original given dataset
CREATE TABLE pan_numbers_dataset (
    pan_numbers TEXT
);

-- Checking the dataset for the missing data, nulls, duplicates and improper casing
-- 1. Identifying missing data
select * from pan_numbers_dataset where pan_numbers is null;

-- 2. Check for duplicates
select pan_numbers, count(*) as counting
from pan_numbers_dataset
group by pan_numbers
having count(*) > 1;

-- 3. Handle leading/trailing spaces
Select * from pan_numbers_dataset where pan_numbers <> trim(pan_numbers);

-- 4. Correct letter case
Select * from pan_numbers_dataset where pan_numbers <> upper(pan_numbers);

-- New cleaned table:
Select distinct upper(trim(pan_numbers)) as PAN_NUMBER
from pan_numbers_dataset
where pan_numbers is not null
and trim(pan_numbers) <> '';

-- Function to check if adjacent characters are repetative. 
-- Returns true if adjacent characters are adjacent else returns false
create or replace function fn_check_adjacent_repetition(p_str text)
returns boolean
language plpgsql
as $$
begin
	for i in 1 .. (length(p_str) -1)
	loop
		if substring(p_str, i, 1) = substring(p_str, i+1, 1)
		then 
			return true;
		end if;
	end loop;
	return false;
end;
$$

-- Function to check if characters are sequencial
-- Returns true if characters are sequencial else returns false
create or replace function fn_check_sequence(p_str text)
returns boolean
language plpgsql
as $$
begin
	for i in 1 .. (length(p_str) -1)
	loop
		if (ascii(substring(p_str, i, 1))+1) = ascii(substring(p_str, i+1, 1))
			then 
				return true;
		end if;
	end loop;
	return false;
end;
$$

-- Checking the functions
Select fn_check_adjacent_repetition('DNRII');
Select fn_check_sequence('ACMDI');


-- Valid or Invalid PAN categorization
create or replace view vw_valid_invalid_pan 
as
with cte_clean_pan as
	(Select distinct upper(trim(pan_numbers)) as PAN_NUMBER
	from pan_numbers_dataset
	where pan_numbers is not null
	and trim(pan_numbers) <> ''),
	cte_valid_pan as
	(Select * from cte_clean_pan
	where fn_check_sequence(substring(PAN_NUMBER, 6,4)) = 'false'
	and fn_check_adjacent_repetition(substring(PAN_NUMBER, 6,4)) = 'false'
	and fn_check_sequence(substring(PAN_NUMBER, 1,5)) = 'false'
	and fn_check_adjacent_repetition(substring(PAN_NUMBER, 1,5)) = 'false'
	and pan_number ~ '^[A-Z]{5}[0-9]{4}[A-Z]$')
Select cln.PAN_NUMBER,
case when vld.PAN_NUMBER is NULL then 'Invalid PAN NUMBER'
	else 'Valid PAN NUMBER'
end as status	
from cte_clean_pan as cln
left join cte_valid_pan as vld on vld.PAN_NUMBER = cln.PAN_NUMBER;

-- Summary report of valid, invalid, total processed, incomplete pans
with cte as
		(Select  
			(Select count(*) from pan_numbers_dataset) as total_processed_pans,
			count(*) filter (where vw.status = 'Invalid PAN NUMBER') as total_invalid_pans,
			count(*) filter (where vw.status = 'Valid PAN NUMBER') as total_valid_pans
		from vw_valid_invalid_pan as vw)
Select total_processed_pans, total_valid_pans, total_invalid_pans,
total_processed_pans - (total_valid_pans+total_invalid_pans) as total_incomplete_pans
from cte;