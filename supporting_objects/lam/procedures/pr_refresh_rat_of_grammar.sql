CREATE OR REPLACE PROCEDURE pr_refresh_rat_of_grammar
(   p_grammar  		IN CLOB
   ,p_source_key    IN VARCHAR2
) AS 
/* Re-create grammar rules and rule alt_tokens from a grammar text p_grammar. The old data of the grammar with the same p_source_key will be deleted beforehand but as one transaction with the newly inserted data
*/
	co_dup_indicator	CONSTANT VARCHAR2(3) := '<+>';
	co_lhs_root_len	    CONSTANT NUMBER := 100;			-- should query value from user_tab_columns! 
	v_source_key			parser_alt_token.source%TYPE;
	vtab_simple_rule 		parser_grammar_rule_simple_col;
	vtab_rule_alt_token 	parser_alt_token_col; 
	v_curr_lhs_root			parser_grammar_rule_simple.lhs_root%TYPE;
	v_new_lhs_root			parser_grammar_rule_simple.lhs_root%TYPE;
BEGIN 
	v_source_key := upper( trim( p_source_key ) );
	-- extract simple rules and persist 
	vtab_simple_rule := f_grammar_2_simple_rules
			( p_grammar 	=> p_grammar 
			 ,p_source_key 	=> v_source_key
			);
dbms_output.put_line ( 'Ln'||$$plsql_line||' xx: '			|| vtab_simple_rule.count );
	IF vtab_simple_rule.count = 0 
	THEN 
		RAISE_APPLICATION_ERROR( -20001, 'Grammar did not yield any simple rules' );
	END IF;
	-- 
	DELETE FROM parser_grammar_rule_simple 
	WHERE source = v_source_key 
	;
	FOR i IN 1 .. nvl( vtab_simple_rule.count, 0 ) 
	-- insert rowwise so we can catch UK violation 
	LOOP 
		BEGIN 
			INSERT INTO parser_grammar_rule_simple 
			(  lhs
			 , rhs
			 , lhs_root
			 , subrule_no
			 , source 
			) 
			VALUES 
			(  vtab_simple_rule( i ).lhs
			 , vtab_simple_rule( i ).rhs
			 , vtab_simple_rule( i ).lhs_root
			 , vtab_simple_rule( i ).subrule_no
			 , v_source_key
			);
		EXCEPTION 
			WHEN dup_val_on_index THEN 
				SELECT lhs_root
				INTO v_curr_lhs_root
				FROM parser_grammar_rule_simple 
				WHERE 1=1 
				  AND vtab_simple_rule( i ).lhs	       = lhs 
				  AND vtab_simple_rule( i ).rhs	       = rhs 
				  -- not part of UK: lhs_root	       =
				  AND vtab_simple_rule( i ).subrule_no = subrule_no
				  AND v_source_key	                   = source
				  ;
				IF v_curr_lhs_root LIKE '%'||co_dup_indicator
				THEN 
					NULL; 	-- no change in row 
				ELSE 
					v_new_lhs_root := 
						CASE 
						WHEN length( v_curr_lhs_root ) > co_lhs_root_len - length( co_dup_indicator ) -- new value would bust 
						THEN substr( v_curr_lhs_root, 1, co_lhs_root_len - length( co_dup_indicator ) )||co_dup_indicator 
						ELSE v_curr_lhs_root || co_dup_indicator
						END;
					IF v_new_lhs_root <> v_curr_lhs_root THEN 
						UPDATE parser_grammar_rule_simple 
							SET lhs_root = v_new_lhs_root
						WHERE 1=1 
						  AND vtab_simple_rule( i ).lhs	       = lhs 
						  AND vtab_simple_rule( i ).rhs	       = rhs 
						  -- not part of UK: lhs_root	       =
						  AND vtab_simple_rule( i ).subrule_no = subrule_no
						  AND v_source_key	                   = source
						  ;
					END IF; -- lhs_root changed?
				END IF;	-- dupe INDICATOR already there 
				pck_std_log.inf ( a_text => substr( 
					'Subrule with '
						||' lhs: '        || vtab_simple_rule( i ).lhs	
						||' rhs: '        || vtab_simple_rule( i ).rhs	
						||' subrule_no: ' || vtab_simple_rule( i ).subrule_no
						||' source:'      || v_source_key 
					,1 , 900 
					) || ' got a dupe with lhs_root: '||vtab_simple_rule( i ).lhs_root 
				);
		END;
	END LOOP;  
	-- Next: extract tokens from simple rules and persist 
	-- 
	vtab_rule_alt_token :=  f_simp_rules_to_alt_tokens
		( p_tab_simple_rules => 	vtab_simple_rule 
		 ,p_source_key =>			v_source_key 
		 );
	-- 
	IF vtab_rule_alt_token.count = 0 
	THEN 
		RAISE_APPLICATION_ERROR( -20001, 'Simples rules (cnt:' ||vtab_simple_rule.count||') did not yield any tokens!' );
	END IF;
	--
	DELETE FROM parser_alt_token 
	WHERE source = v_source_key 
	;
	INSERT INTO parser_alt_token 
	(	lhs,		alt_no,			position,	symbol,			source 
	) 
	SELECT DISTINCT t.lhs,	t.alt_no,		t.position, t.symbol,		v_source_key 
	FROM TABLE ( vtab_rule_alt_token ) t
	;
	--
	COMMIT; 
	-- 
END;
/	