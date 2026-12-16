
-- ============================================================
-- SQL PROJECT: DATA CLEANING - COMPANY LAYOFFS DATASET
-- Tool: MySQL Workbench
-- Objective: Clean and standardise raw layoffs data
-- ============================================================


-- ============================================================
-- STEP 1: UNDERSTANDING THE ORIGINAL DATASET
-- ============================================================

-- Display all records and columns from the original layoffs table.
-- Purpose: Understand the structure and contents of the raw dataset.
-- Expected Output: All records with their nine original columns.

SELECT *
FROM layoffs;


-- ============================================================
-- STEP 2: CREATING A STAGING TABLE
-- ============================================================

-- Create a new table with exactly the same structure as the original
-- layoffs table.
-- Purpose: Preserve the original dataset and perform cleaning
-- operations on a separate working table.
-- Expected Output: A new empty table named layoffs_staging.

CREATE Table layoffs_staging
like layoffs;


-- Verify that the staging table has been created.
-- Expected Output: The column structure of the new staging table.
-- Since the table is newly created, it contains no records yet.

SELECT *
FROM layoffs_staging;


-- Copy all records from the original table into the staging table.
-- Purpose: Create a working copy of the original dataset.
-- Expected Output: All original records inserted into layoffs_staging.

INSERT layoffs_staging
SELECT *
from layoffs;


-- ============================================================
-- STEP 3: INITIAL DATA QUALITY CHECK
-- ============================================================

-- Before cleaning the data, identify the number of missing values
-- in each column of the staging table.
--
-- COUNT(*) calculates the total number of records.
-- SUM(column IS NULL) counts how many records contain NULL values
-- in the specified column.
--
-- Purpose: Establish the initial data quality condition.
-- Expected Output: One summary row showing total records and
-- missing values for each column.

SELECT
    COUNT(*) AS total_records,
    SUM(company IS NULL) AS missing_company,
    SUM(location IS NULL) AS missing_location,
    SUM(industry IS NULL) AS missing_industry,
    SUM(total_laid_off IS NULL) AS missing_total_laid_off,
    SUM(percentage_laid_off IS NULL) AS missing_percentage,
    SUM(`date` IS NULL) AS missing_date,
    SUM(stage IS NULL) AS missing_stage,
    SUM(country IS NULL) AS missing_country,
    SUM(funds_raised_millions IS NULL) AS missing_funds
FROM layoffs_staging;


-- ============================================================
-- STEP 4: IDENTIFYING DUPLICATE RECORDS
-- ============================================================

-- The original dataset does not contain a unique identifier
-- or primary key to distinguish individual records.
--
-- Therefore, ROW_NUMBER() is used to assign a sequential number
-- to records that have identical values across all nine columns.
--
-- PARTITION BY groups records having matching values.
-- ROW_NUMBER() assigns a number to each record within that group.
--
-- A row_num of 1 represents the first record in a group.
-- A row_num greater than 1 identifies an additional matching record.
--
-- The CTE (Common Table Expression) temporarily stores the
-- numbered records so that duplicate records can be identified.
--
-- Expected Output: Only records with row_num greater than 1.
-- These are the records identified as duplicates.

WITH duplicate_cte as 
(
SELECT * , ROW_NUMBER() OVER(
PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`,stage, country, funds_raised_millions 
) AS row_num
FROM layoffs_staging
)
SELECT * 
FROM duplicate_cte 
WHERE row_num > 1;


-- ============================================================
-- STEP 5: CREATING A SECOND STAGING TABLE
-- ============================================================

-- The previous CTE identifies duplicate records.
-- To retain the row numbers and perform the deletion, a second
-- staging table is created with an additional column named row_num.
--
-- This table contains the same nine original columns and one
-- additional integer column for storing the row numbers.
--
-- Expected Output: A new empty table named layoffs_staging2.

CREATE TABLE `layoffs_staging2` (
  `company` text,
  `location` text,
  `industry` text,
  `total_laid_off` int DEFAULT NULL,
  `percentage_laid_off` text,
  `date` text,
  `stage` text,
  `country` text,
  `funds_raised_millions` int DEFAULT NULL,
  `row_num` int
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;


-- Verify the structure of the second staging table.
-- Expected Output: The table columns, including the additional row_num column.
-- The table is empty at this stage.

select *
from layoffs_staging2;


-- ============================================================
-- STEP 6: INSERTING NUMBERED RECORDS INTO THE SECOND TABLE
-- ============================================================

-- Copy all records from layoffs_staging into layoffs_staging2.
--
-- ROW_NUMBER() assigns a number to records with matching values.
-- The additional row_num column stores this generated number.
--
-- Purpose: Prepare the records for duplicate removal.
--
-- Expected Output: All staging records inserted into layoffs_staging2,
-- with each record carrying its corresponding row_num value.

INSERT INTO layoffs_staging2
SELECT * , ROW_NUMBER() OVER(
PARTITION BY company, location, industry, total_laid_off, percentage_laid_off, `date`,stage, country, funds_raised_millions 
) AS row_num
FROM layoffs_staging;


-- ============================================================
-- STEP 7: REMOVING DUPLICATE RECORDS
-- ============================================================

-- Delete records where row_num is greater than 1.
--
-- The first record in each matching group (row_num = 1) is retained.
-- Additional matching records (row_num = 2 or higher) are deleted.
--
-- Purpose: Remove duplicate records while retaining one record
-- from each group.
--
-- Expected Output: Duplicate rows are deleted from layoffs_staging2.

DELETE
FROM layoffs_staging2
WHERE row_num > 1;


-- ============================================================
-- STEP 8: STANDARDISATION OF DATA
-- ============================================================

-- Review the records after duplicate removal.
-- Purpose: Inspect the working dataset before standardisation.
-- Expected Output: All remaining records in layoffs_staging2.

select *
from layoffs_staging2;


-- Identify distinct country values and compare them with
-- the values after removing trailing full stops.
--
-- DISTINCT returns unique country values.
-- TRIM(TRAILING '.' FROM country) removes a full stop
-- from the end of a country name.
--
-- Purpose: Identify inconsistent country naming conventions.
-- Expected Output: Original country values alongside their
-- standardised versions.

Select DISTINCT country ,
TRIM(TRAILING '.' FROM country)
FROM layoffs_staging2
ORDER BY 1;


-- Standardise country names beginning with United States
-- by removing any trailing full stop.
--
-- Purpose: Make country naming consistent.
-- Expected Output: Matching country records are updated.

UPDATE layoffs_staging2
SET country = trim(TRAILING '.' FROM country)
WHERE country LIKE "United States%";


-- ============================================================
-- STEP 9: STANDARDISING THE DATE COLUMN
-- ============================================================

-- Inspect the existing date values and test their conversion.
--
-- STR_TO_DATE() converts text representing a date into
-- a MySQL date value.
-- '%m/%d/%Y' represents the source date pattern:
-- Month / Day / Year.
--
-- Purpose: Check whether the text-based dates can be
-- interpreted as valid dates.
--
-- Expected Output: Original date values alongside their
-- converted date values.

SELECT `date`,
STR_TO_DATE(`date`, '%m/%d/%Y')
FROM layoffs_staging2;


-- Update the date column using STR_TO_DATE().
-- Purpose: Convert the existing text-based date values
-- into MySQL date values.
-- Expected Output: The date column is updated with converted values.

UPDATE layoffs_staging2
SET `date` = STR_TO_DATE(`date`, '%m/%d/%Y');


-- Review the records after converting the date values.
-- Expected Output: Updated records in the staging table.

SELECT *
FROM layoffs_staging2;


-- Change the actual column data type from TEXT to DATE.
--
-- STR_TO_DATE() interprets and converts the date value.
-- ALTER TABLE changes the underlying column data type.
--
-- Purpose: Store dates using the appropriate MySQL DATE data type.
-- Expected Output: The date column now has the DATE data type.

ALTER TABLE layoffs_staging2
MODIFY column `date` DATE;


-- ============================================================
-- STEP 10: INVESTIGATING NULL VALUES
-- ============================================================

-- Identify records where both total_laid_off and
-- percentage_laid_off are NULL.
--
-- IS NULL checks whether a column contains a missing value.
-- AND ensures that both conditions must be true.
--
-- Purpose: Investigate records where both layoff count
-- and layoff percentage information are unavailable.
--
-- Expected Output: Records where both columns have NULL values.

SELECT *
FROM layoffs_staging2
WHERE total_laid_off IS NULL
AND percentage_laid_off is null;


-- ============================================================
-- STEP 11: INVESTIGATING MISSING INDUSTRY VALUES
-- ============================================================

-- Identify records where the industry column contains
-- either an empty string or a NULL value.
--
-- An empty string ('') and NULL are different values in SQL.
--
-- Purpose: Find records where industry information is missing.
-- Expected Output: Company names and their missing industry values.

SELECT company, industry
FROM layoffs_staging2
WHERE industry  = '' or industry is null;


-- ============================================================
-- STEP 12: USING A SELF-JOIN TO INVESTIGATE INDUSTRY VALUES
-- ============================================================

-- Join the staging table with itself using the company column.
--
-- L1 represents the first instance of the table.
-- L2 represents the second instance of the same table.
--
-- The join matches records belonging to the same company.
--
-- Purpose: Check whether another record for the same company
-- contains an industry value that could help populate
-- the missing industry information.
--
-- Expected Output: Matching company records with their
-- industry values from both table references.

select L1.company, L2.industry, L1.industry
from layoffs_staging2 L1
Join layoffs_staging2 L2
     ON L1.company = L2.company
     WHERE L1.industry IS NULL or L1.industry = ''
     AND L2.industry is not null;


-- ============================================================
-- STEP 13: REPLACING BLANK INDUSTRY VALUES WITH NULL
-- ============================================================

-- Convert empty strings in the industry column into NULL.
--
-- Purpose: Standardise missing industry values so that
-- all missing values can be handled consistently.
--
-- Expected Output: Blank industry values are replaced with NULL.

UPDATE layoffs_staging2
SET industry = NULL
WHERE industry = '';


-- ============================================================
-- STEP 14: POPULATING MISSING INDUSTRY VALUES
-- ============================================================

-- Perform another self-join between the two table references.
--
-- L1 represents records where industry is missing.
-- L2 represents matching company records containing
-- a non-NULL industry value.
--
-- The UPDATE statement uses the industry value from L2
-- to populate the missing industry value in L1.
--
-- Purpose: Recover missing industry information where
-- another record for the same company contains a value.
--
-- Expected Output: Matching records with missing industry
-- values are updated using the corresponding industry value.

UPDATE layoffs_staging2 L1
Join layoffs_staging2 L2
     ON L1.company = L2.company
SET L1.industry = L2.industry
WHERE (L1.industry IS NULL OR L1.industry = '')
AND L2.industry IS NOT NULL;


-- ============================================================
-- STEP 15: VALIDATING REMAINING MISSING INDUSTRY VALUES
-- ============================================================

-- Count the total records and identify how many industry
-- values are still missing after the update.
--
-- Purpose: Validate whether the self-join successfully
-- populated the missing industry values.
--
-- Expected Output: One summary row containing the total
-- number of records and remaining missing industry values.

SELECT
COUNT(*) AS total_records,
SUM(industry IS NULL) AS remaining_missing_industry
FROM layoffs_staging2;


-- Display the company names for which industry information
-- is still missing.
--
-- Purpose: Investigate the remaining unresolved records.
--
-- Expected Output: Company names and NULL or blank industry values.

SELECT company, industry
FROM layoffs_staging2
WHERE industry IS NULL OR industry = '';


-- ============================================================
-- STEP 16: FINAL DATA QUALITY VALIDATION
-- ============================================================

-- Perform a final missing-value assessment across all columns.
--
-- COUNT(*) calculates the total number of records.
-- SUM(column IS NULL) counts missing values in each column.
--
-- Purpose: Review the overall data quality after the
-- cleaning operations performed in this project.
--
-- Expected Output: One summary row showing the total records
-- and remaining NULL values in all nine original columns.
--
-- These results can be used to document the final cleaning
-- outcome in the GitHub project README.

SELECT
    COUNT(*) AS total_records,
    SUM(company IS NULL) AS missing_company,
    SUM(location IS NULL) AS missing_location,
    SUM(industry IS NULL) AS missing_industry,
    SUM(total_laid_off IS NULL) AS missing_total_laid_off,
    SUM(percentage_laid_off IS NULL) AS missing_percentage,
    SUM(`date` IS NULL) AS missing_date,
    SUM(stage IS NULL) AS missing_stage,
    SUM(country IS NULL) AS missing_country,
    SUM(funds_raised_millions IS NULL) AS missing_funds
FROM layoffs_staging2;


-- ============================================================
-- END OF DATA CLEANING PROJECT
-- ============================================================
