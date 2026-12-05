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
   * lhs: idem 	alternative 1	rhs = square brackets removed and remaining symbols 
   * lhs: idem 	alternative 2	rhs = the content within the square brackets removed

	Example produces: 
	 anonym_block (alternative 1 ) 	::= declare_section begin_block 
	 anonym_block (alternative 2 )	::=                 begin_block 
	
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
	v_new_rhs		VARCHAR2(1000);
	v_temp_tokens   sys.odciVarchar2List;
	v_open_idx		NUMBER;
	v_close_idx		NUMBER;
BEGIN 
	v_open_idx 	:= p_open_idx;
	v_close_idx	:= p_close_idx;
	IF v_open_idx IS NULL OR v_close_idx IS NULL 
	THEN 
		DECLARE 
			v_type_dummy 	VARCHAR2(100);
		BEGIN 
			pr_locate_first_bracket_pair
				(p_input_tokens => p_rhs_tokens
				,po_type        => v_type_dummy 
				,po_open_idx    => v_open_idx 
				,po_close_idx   => v_close_idx 
				);
			IF v_type_dummy <> 'SQUARE_BRK' 
			THEN 
				RAISE_APPLICATION_ERROR( -20001, 'No brackets positions given and no square brackets pair found!' );
			END IF;
		END;
	END IF; 
	dbms_output.put_line ( $$plsql_unit||':'||$$plsql_line||' v_open_idx: '||v_open_idx ||' v_close_idx: '|| v_close_idx);
	-- 
	-- Row/Alternative 1 with brackets removed 
	WITH ordered AS (
		SELECT column_value 	AS tok 
			,  ROWNUM			AS pos 
		FROM TABLE ( p_rhs_tokens )
		ORDER BY pos 
	)
	SELECT listagg( tok , ' ' ) WITHIN GROUP ( ORDER BY pos )
	INTO v_new_rhs
	FROM ordered 
	WHERE pos NOT IN ( v_open_idx , v_close_idx )
	;
	v_return.extend ;
	v_return( v_return.last ) := parser_grammar_rule_simple_rec 
            ( lhs        => p_lhs
             ,rhs        => v_new_rhs
             ,lhs_root   => p_lhs_root
             ,subrule_no => 1 
             ,source     => p_source
            );
	-- 
	-- Row/Alternative 2 with bracketed content removed 
	WITH ordered AS (
		SELECT column_value 	AS tok 
			,  ROWNUM			AS pos 
		FROM TABLE ( p_rhs_tokens )
		ORDER BY pos 
	)
	SELECT listagg ( tok, ' ' ) WITHIN GROUP ( ORDER BY pos )
	INTO v_new_rhs 
	FROM ordered 
	WHERE pos NOT BETWEEN v_open_idx AND v_close_idx
	;
	v_return.extend ;
	v_return( v_return.last ) := parser_grammar_rule_simple_rec 
            ( lhs        => p_lhs
             ,rhs        => v_new_rhs
             ,lhs_root   => p_lhs_root
             ,subrule_no => 2
             ,source     => p_source
            );
	-- 
	RETURN v_return;
END;
/