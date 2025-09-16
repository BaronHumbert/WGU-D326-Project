-- B: Transformation function for 5% commission rate  

CREATE OR REPLACE FUNCTION convert_commission(total_input NUMERIC(10,2)) RETURNS NUMERIC AS $$  
DECLARE  
	total NUMERIC(10,2);  
BEGIN  
	total := total_input * 0.05;  
RETURN total;  
END;  
$$ LANGUAGE plpgsql  
 

--C1: Create detailed table from staff and payment  

CREATE TABLE staff_rentals (  
	staff_id INTEGER PRIMARY KEY,  
	first_name VARCHAR(20),  
	last_name VARCHAR(20),  
	store_id INTEGER,  
	total_rentals NUMERIC(10,2) 
);  

--C2: Create summary table  

CREATE TABLE staff_performance(  
	staff_id INTEGER PRIMARY KEY,  
	staff_name VARCHAR(40),  
	staff_sales NUMERIC,  
	staff_commission NUMERIC(10, 2)  
); 

--D: Extract raw data for detailed table  

INSERT INTO staff_rentals (staff_id, first_name, last_name, store_id, total_rentals)  
SELECT  
	s.staff_id,  
	s.first_name,  
	s.last_name,  
	s.store_id,  
	SUM(p.amount) AS total_rentals  
FROM staff s  
LEFT JOIN payment p ON s.staff_id = p.staff_id  
GROUP BY s.staff_id, s.first_name, s.last_name, s.store_id; 

--E: Trigger for updating summary table  

CREATE OR REPLACE FUNCTION refresh_summary()  
RETURNS TRIGGER AS $$  
DECLARE  
	staff_name VARCHAR(40);  
	staff_commission NUMERIC(10,2);  
BEGIN  
	staff_name := NEW.first_name || ' ' || NEW.last_name;  
	staff_commission := convert_commission(NEW.total_rentals); 

INSERT INTO staff_performance(staff_id, staff_name, staff_sales, staff_commission)  
	VALUES (NEW.staff_id, staff_name, NEW.total_rentals, staff_commission)  
	ON CONFLICT (staff_id)  
	DO UPDATE SET  
   		staff_name = EXCLUDED.staff_name,  
    		staff_sales = EXCLUDED.staff_sales,  
    		staff_commission = EXCLUDED.staff_commission;  
RETURN NULL; 
  

END; $$ LANGUAGE plpgsql 

DROP TRIGGER IF EXISTS trg_refresh_summary ON staff_rentals; 

CREATE TRIGGER trg_refresh_summary AFTER INSERT OR UPDATE ON staff_rentals FOR EACH ROW EXECUTE FUNCTION refresh_summary(); 

 

--F: Create stored procedure for refreshing  

CREATE OR REPLACE PROCEDURE refresh_all()  
AS $$  
	BEGIN  
	DELETE FROM staff_rentals;  
	INSERT INTO staff_rentals (staff_id, first_name, last_name, store_id, total_rentals) 	SELECT  
	s.staff_id,  
	s.first_name,  
	s.last_name,  
	s.store_id,  
	SUM(p.amount) AS total_rentals  
	FROM staff s  
	LEFT JOIN payment p ON s.staff_id = p.staff_id  
	GROUP BY s.staff_id, s.first_name, s.last_name, s.store_id;  
END;  
$$ LANGUAGE plpgsql 

CALL refresh_all(); 

SELECT * FROM staff_rentals;  
SELECT * FROM staff_performance; 