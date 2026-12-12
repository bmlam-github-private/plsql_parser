CREATE OR REPLACE FUNCTION f_1_ebnf_to_simple_rules 
( p_lhs		VARCHAR2 
 ,p_rhs		VARCHAR2 
 ,p_source  VARCHAR2 DEFAULT 'DUMMY'
) 
RETURN parser_grammar_rule_simple_col
AS     
	co_brack_type_round 	CONSTANT VARCHAR2( 100 ) := upper('round_brk');
	co_brack_type_curly 	CONSTANT VARCHAR2( 100 ) := upper('curly_brk');
	co_brack_type_square 	CONSTANT VARCHAR2( 100 ) := upper('square_brk');
	co_brk_suffix_map_json	CONSTANT VARCHAR2( 1000 ) := '{ "ROUND_BRK": "_gr_", "CURLY_BRK": "_0n_", "SQUARE_BRK": "_op_" }' ;
	co_nl  			CONSTANT VARCHAR2(2) := chr(10);
	-- 
	v_return      		parser_grammar_rule_simple_col :=  parser_grammar_rule_simple_col();
	--
    v_rules_1st_gen 	parser_grammar_rule_simple_col :=  parser_grammar_rule_simple_col();
    v_rules_2nd_gen 	parser_grammar_rule_simple_col :=  parser_grammar_rule_simple_col();
	v_return_temp 		parser_grammar_rule_simple_col :=  parser_grammar_rule_simple_col(); -- do we really need both this and v_rules_2nd_gen ?
    v_new_rules 		parser_grammar_rule_simple_col;
	v_rhs_tokens		sys.odciVarchar2List;
	v_innermost_bracket 	VARCHAR2(100);
	v_bracket_type 		VARCHAR2(100);
	v_new_rhs 			VARCHAR2(4000);
	v_outer_loop_cnt  	NUMBER := 0;
	v_open_idx  		NUMBER ;
	v_clos_idx  		NUMBER ;
	v_non_flat_cnt  	NUMBER;
	-- ======================================================================
	FUNCTION f_get_non_flats_count ( p_rhs   VARCHAR2 ) 
	RETURN NUMBER 
	AS 
		v_return NUMBER;
	BEGIN 	
		SELECT COUNT(1) 
		INTO v_return 
		FROM TABLE ( parser_rule_util. dbx_tokenize_rhs( p_rhs) ) t
		WHERE t.column_value IN 
				( '(', ')'
				 ,'[', ']'
				 ,'{', '}'
				 ,'|'
				)
				;
		RETURN v_return; 
	END f_get_non_flats_count ;
	-- ======================================================================
BEGIN 
-- *****************************************
-- dbms_output.disable; 
-- *****************************************
	IF p_lhs IS NULL THEN 
		RETURN v_return_temp;
	END IF;
	-- convert to ebnf rule tokens 
		dbms_output.put_line($$plsql_unit||':'||$$plsql_line
			||' p_lhs len: ' ||  length( p_lhs)
			||' p_rhs len: ' ||  length( p_rhs)
			||' p_rhs len: ' ||  length( p_rhs)
			);
	v_rhs_tokens := parser_rule_util.dbx_tokenize_rhs ( p_rhs );
	-- populate array with root rule  
	v_rules_1st_gen.extend;
	v_rules_1st_gen(v_rules_1st_gen.last) := parser_grammar_rule_simple_rec 
			( lhs		=> p_lhs 
 			 ,rhs		=> p_rhs 
 			 ,subrule_no=> 0
 			 ,lhs_root	=> p_lhs 
 			 ,source	=> p_source 
			) ;
	-- 
	-- we hope that eventually all work rules will have been consumed and found surrogates in v_return_temp 
	
	WHILE v_rules_1st_gen.count > 0 LOOP 
		v_rules_2nd_gen := parser_grammar_rule_simple_col();
		-- 
		v_outer_loop_cnt := v_outer_loop_cnt + 1;
		dbms_output.put_line('********************** OUTER LOOP ***************************************');
		dbms_output.put_line('********************** Iteration '|| v_outer_loop_cnt ||' ***************************************');
		IF v_outer_loop_cnt > 9 
		THEN 
			RAISE_APPLICATION_ERROR( -20001, 'Outer loop has repeated '||v_outer_loop_cnt||' times!' );
		END IF;
		--
		dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_rules_1st_gen.count: ' ||  v_rules_1st_gen.count);
		EXIT WHEN v_rules_1st_gen.count = 0;
		--
		-- for traceability, all intermediate rules are also to be returned, even if they are not "simple",
		v_return_temp := v_return_temp MULTISET UNION ALL v_rules_1st_gen;
		--
		-- process 1st generation 
		--
		FOR ix_1st_gen IN 1 .. v_rules_1st_gen.count 
		LOOP 
			v_new_rules := parser_grammar_rule_simple_col();
			-- 
			dbms_output.put_line('********************** 1st-gen rule '||ix_1st_gen ||' ***************************************');
			dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' lhs: ' ||  v_rules_1st_gen( ix_1st_gen ).lhs );
			dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' rhs: ' ||  v_rules_1st_gen( ix_1st_gen ).rhs );
			-- 
			v_rhs_tokens := parser_rule_util.dbx_tokenize_rhs ( v_rules_1st_gen (ix_1st_gen).rhs  );
			--
			pr_get_innermost_bracket_pair(
				p_input_tokens => v_rhs_tokens,
				po_type        => v_innermost_bracket,
				po_open_idx    => v_open_idx,
				po_close_idx   => v_clos_idx
			);
			dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_innermost_bracket: ' || v_innermost_bracket );
			--
			CASE 
			--
			WHEN v_innermost_bracket = co_brack_type_round
			THEN 			-- procedure rules for iteration 0 to N times 
				v_new_rules:=  f_ebnf_flatten_group 
					( p_lhs			=>  v_rules_1st_gen(ix_1st_gen).lhs 
					 ,p_lhs_root	=> p_lhs
					 ,p_rhs_tokens	=> v_rhs_tokens 
					 ,p_open_idx	=> v_open_idx
					 ,p_close_idx	=> v_clos_idx 
					 ,p_source  	=> p_source
					) ;
				dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_new_rules.count: ' ||  v_new_rules.count);
			--
			WHEN v_innermost_bracket = co_brack_type_curly
			THEN 			-- procedure rules for iteration 0 to N times 
				v_new_rules:=  f_ebnf_flatten_repetition 
					( p_lhs			=>  v_rules_1st_gen(ix_1st_gen).lhs 
					 ,p_lhs_root	=> p_lhs
					 ,p_rhs_tokens	=> v_rhs_tokens 
					 ,p_open_idx	=> v_open_idx
					 ,p_close_idx	=> v_clos_idx 
					 ,p_source  	=> p_source
					) ;
				dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_new_rules.count: ' ||  v_new_rules.count);
			-- 
			WHEN v_innermost_bracket = co_brack_type_square
			THEN       	-- produce rules for occurence 0 or 1 
				v_new_rules:=  f_ebnf_flatten_optional 
					( p_lhs			=>  v_rules_1st_gen(ix_1st_gen).lhs 
					 ,p_lhs_root	=> p_lhs
					 ,p_rhs_tokens	=> v_rhs_tokens 
					 ,p_open_idx	=> v_open_idx
					 ,p_close_idx	=> v_clos_idx 
					 ,p_source  	=> p_source
					) ;
			dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_new_rules.count: ' ||  v_new_rules.count);
			-- 
			WHEN v_innermost_bracket IS NULL 
			THEN 
			 	-- assume there are pipes 
							-- example   access ::= read | write 
							-- becomes 	 access ::= read  (1) 
							-- becomes 	 access ::= wirte (2) 
				v_new_rules := f_ebnf_flatten_alternatives
						( p_lhs        => v_rules_1st_gen(ix_1st_gen).lhs
						 ,p_lhs_root   => p_lhs
						 ,p_rhs_tokens => v_rhs_tokens
						,p_source  	=> p_source
						);
        dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' ***** v_new_rules.count: ' ||  v_new_rules.count ||' ***************');
			ELSE 
				RAISE_APPLICATION_ERROR( -20001, 'Return value of f_rule_is_simple not expected: '||v_innermost_bracket );
			END CASE;
			--
			dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_rules_2nd_gen.count: ' ||  v_rules_2nd_gen.count);
			-- gateway to route new rules to "final" or "need-further-processing" 
			FOR iw IN 1 .. v_new_rules.count LOOP 
				 v_non_flat_cnt := f_get_non_flats_count( p_rhs=> v_new_rules( iw ).rhs ) ;
				dbms_output.put_line('   new rule '||iw||' lhs: ' ||  rpad(v_new_rules( iw ).lhs, 50, ' ') ||iw||' rhs: ' ||  v_new_rules( iw ).rhs ||' v_non_flat_cnt: '||v_non_flat_cnt );
				IF v_non_flat_cnt  = 0 
				THEN 
					v_return.extend; v_return( v_return.last ) := v_new_rules( iw );
				ELSE 
					v_rules_2nd_gen.extend; v_rules_2nd_gen( v_rules_2nd_gen.last ) := v_new_rules( iw );
					v_return_temp.extend; 	v_return_temp  ( v_return_temp.last   ) := v_new_rules( iw );
				END IF;
			END LOOP;
			--v_rules_2nd_gen := v_rules_2nd_gen MULTISET UNION ALL v_new_rules;
		END LOOP; -- over v_rules_1st_gen 
		dbms_output.put_line ( rpad( '*', 80, '*' ) );
        dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_return.count:        ' ||  v_return.count);
        dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_rules_2nd_gen.count: ' ||  v_rules_2nd_gen.count);
		v_rules_1st_gen := v_rules_2nd_gen;
		v_rules_2nd_gen := parser_grammar_rule_simple_col();
		-- 
	END LOOP; -- loop forever with loop count check 
	-- Filter to simple rules for return 
	FOR i IN 1 .. v_return_temp.count 
	LOOP
		v_non_flat_cnt := f_get_non_flats_count ( p_rhs => v_return_temp( i ).rhs );
		IF v_non_flat_cnt = 0 
		THEN 
			v_return.extend;
			v_return( v_return.last ) := v_return_temp( i );
		END IF;
	END LOOP;
	-- 
	dbms_output.put_line($$plsql_unit||':'||$$plsql_line||' v_return.count: ' ||  v_return.count ||' v_return_temp.count: ' ||  v_return_temp.count );
	RETURN v_return;
END;
/