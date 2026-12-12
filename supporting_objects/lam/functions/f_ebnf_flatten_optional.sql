CREATE OR REPLACE FUNCTION f_ebnf_flatten_optional 
( p_lhs			VARCHAR2 
 ,p_lhs_root	VARCHAR2 
 ,p_rhs_tokens	sys.odciVarchar2List 
 ,p_open_idx	NUMBER 
 ,p_close_idx	NUMBER 
 ,p_source  VARCHAR2 DEFAULT 'DUMMY'
) RETURN parser_grammar_rule_simple_col
/* When an EBNF rule rhs is bracketed by square brackets, meaning the symbol within the brackets may or may not occur.

  Example: 
	anonym_block ::= [declare_section] begin_block 

   The function produces these new rules: 
   * lhs: idem 	alternative 1a  rhs = square brackets removed and remaining symbols 
   * lhs: idem 	alternative 1b  rhs = replacement_of_bracketed_content_if_pipes_exist_inside ... remaining symbols 
   * lhs: idem 	alternative 2	rhs = the content within the square brackets removed

	Example produces: 
	 anonym_block (alternative 1 ) 	::= declare_section begin_block 
	 anonym_block (alternative 2 )	::=                 begin_block 
	
	Special treatment wheh RHS is completely with the brackets! 
	
	Discarded solution: following is discarded because if epsilon is right at the beginning, we can not match it! 
	  the function returns two rows plus 1 row, each represented by type parser_grammar_rule_simple.
	  row 1 has the same lhs, but the rhs is mutated with the bracketed elements replaced by a new subrule which is named lhs + _<abbreviation_of_first_key>_ 
	  row 2 has as lhs the new subrule name constructed above and all bracketed symbols except the brackets. This subrule indicates all symbols within the brackets are expected   
	  row 3 has the the lhs as above but epsilon as rhs. 
	  In the end the next step of parsing deals with the two alternatives for the same LHS without dealing with square brackets 
*/
AS
	v_return parser_grammar_rule_simple_col := parser_grammar_rule_simple_col();
	v_head			VARCHAR2(1000);
	v_tail			VARCHAR2(1000);
	v_replace_in_orig_rhs		VARCHAR2(1000);
	v_child_lhs		parser_grammar_rule_simple.lhs%TYPE;
	v_child_rhs		parser_grammar_rule_simple.rhs%TYPE;
	v_replacement_tokens   sys.odciVarchar2List := sys.odciVarchar2List() ;
	v_pipe_cnt 		NUMBER; 
BEGIN 
	dbms_output.put_line ( $$plsql_unit||':'||$$plsql_line||' p_open_idx: '||p_open_idx ||' p_close_idx: '|| p_close_idx);
	-- SPECIAL CASE: rhs is completely within bracket 
	IF p_open_idx = 1 AND p_close_idx = p_rhs_tokens.count 
	THEN 
		FOR i IN 2 .. p_rhs_tokens.count - 1
		LOOP 
			v_replace_in_orig_rhs := CASE WHEN v_replace_in_orig_rhs IS NOT NULL THEN v_replace_in_orig_rhs||' ' END 
			|| p_rhs_tokens( i )
			;
		END LOOP; 
		v_return.extend ;
		v_return( v_return.last ) := parser_grammar_rule_simple_rec 
				( lhs        => p_lhs
				 ,rhs        => v_replace_in_orig_rhs
				 ,lhs_root   => p_lhs_root
				 ,subrule_no => 1 
				 ,source     => p_source
				);
		-- 
		v_return.extend ;
		v_return( v_return.last ) := parser_grammar_rule_simple_rec 
				( lhs        => p_lhs
				 ,rhs        => 'EPSILON' 
				 ,lhs_root   => p_lhs_root
				 ,subrule_no => 2
				 ,source     => p_source
				);
		-- 
		RETURN v_return; 
		-- 
	END IF;
	-- 
	-- Row/Alternative 1 with brackets removed 
	FOR i IN 1 .. p_rhs_tokens.count  
	LOOP 
		CASE
		WHEN 	i < p_open_idx 
		THEN -- head 
			  v_head := CASE WHEN v_head IS NOT NULL THEN v_head||' ' END 
				||p_rhs_tokens(i)
				;
		WHEN i BETWEEN p_open_idx AND p_close_idx 
		THEN 
			  v_replacement_tokens.extend; v_replacement_tokens( v_replacement_tokens.last ) := p_rhs_tokens(i); 
		WHEN i > p_close_idx 
		THEN -- tail 
			  v_tail := CASE WHEN v_tail IS NOT NULL THEN v_tail||' ' END 
				||p_rhs_tokens(i)
				;
		END CASE;
	END LOOP;
	-- Check if there are pipes in v_replacement_tokens 
	SELECT count(1) 
	INTO v_pipe_cnt 
	FROM TABLE( v_replacement_tokens ) t
	WHERE t.column_value = '|'
	;
	-- From the bracketed tokens build replacement with or withOUT new symbol  
	FOR i IN 1 .. v_replacement_tokens.count LOOP 
		IF 	v_pipe_cnt = 0 
		THEN -- replacement are the tokens without brackets 
			IF i BETWEEN 2 AND v_replacement_tokens.count - 1 
			THEN 
				v_replace_in_orig_rhs := CASE WHEN v_replace_in_orig_rhs IS NOT NULL THEN v_replace_in_orig_rhs||' ' END 
					|| v_replacement_tokens( i )
					;
			END IF;
		ELSE -- replacement is a new symbol, the child rhs being the bracketed content including brackets 
			v_child_rhs := CASE WHEN v_child_rhs IS NOT NULL THEN v_child_rhs||' ' END 
				|| v_replacement_tokens( i )
				;
		END IF;
	END LOOP;
	-- 
	IF v_pipe_cnt = 0 
	THEN 
		v_return.extend ;
		v_return( v_return.last ) := parser_grammar_rule_simple_rec 
				( lhs        => p_lhs
				 ,rhs        => v_head||' '||v_replace_in_orig_rhs||' '||v_tail 
				 ,lhs_root   => p_lhs_root
				 ,subrule_no => 1 
				 ,source     => p_source
				);
	ELSE 
		v_child_lhs := f_make_short_new_name( p_prefix => p_lhs, p_tokens=> v_replacement_tokens );
		--
		-- bracketed content replaced by new symbol 
		v_return.extend ;
		v_return( v_return.last ) := parser_grammar_rule_simple_rec 
				( lhs        => p_lhs
				 ,rhs        => v_head||' '||v_child_lhs||' '||v_tail 
				 ,lhs_root   => p_lhs_root
				 ,subrule_no => 1 
				 ,source     => p_source
				);
		-- child rule due to pipes 
		v_return.extend ;
		v_return( v_return.last ) := parser_grammar_rule_simple_rec 
				( lhs        => v_child_lhs
				 ,rhs        => v_child_rhs 
				 ,lhs_root   => p_lhs_root
				 ,subrule_no => 1 
				 ,source     => p_source
				);
	END IF;
	-- 
	-- Row/Alternative 2 with bracketed content removed 
	v_return.extend ;
	v_return( v_return.last ) := parser_grammar_rule_simple_rec 
            ( lhs        => p_lhs
             ,rhs        => v_head||' '||v_tail 
             ,lhs_root   => p_lhs_root
             ,subrule_no => 2
             ,source     => p_source
            );
	-- 
	RETURN v_return;
END;
/