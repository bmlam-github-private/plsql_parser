CREATE OR REPLACE FUNCTION f_ebnf_flatten_group 
( p_lhs			VARCHAR2 
 ,p_lhs_root	VARCHAR2 
 ,p_rhs_tokens	sys.odciVarchar2List 
 ,p_open_idx	NUMBER 
 ,p_close_idx	NUMBER 
 ,p_source  VARCHAR2 DEFAULT 'DUMMY'
) RETURN parser_grammar_rule_simple_col
/* When an EBNF rule rhs is bracketed by round brackets, meaning the symbol within the brackets must be replaced with a new symbol. 
   Even if we assume that no other brackets occur between the open and close bracket, the replacement minimize the total amount of 
   rhs tokens when all rules procedured from the original EBNF are considered.

  Example: 
	some_stuff ::= a b ( c d ) e 

  Example produces: 
   * lhs: some_stuff 	alternative 1	rhs = a b new_symbo e 
   * lhs: new_symbol 	alternative 1	rhs = c d 
*/
AS
	v_return parser_grammar_rule_simple_col := parser_grammar_rule_simple_col();
	v_alt_rule_rhs		VARCHAR2(1000);
	v_child_rule_rhs	VARCHAR2(1000);
	v_new_symbol		VARCHAR2(100);
BEGIN 
	v_new_symbol := p_lhs||'_g';
	dbms_output.put_line ( $$plsql_unit||':'||$$plsql_line||' p_open_idx: '||p_open_idx ||' p_close_idx: '|| p_close_idx);
	-- 
	-- Row/Alternative 1 with brackets removed 
	FOR i IN 1 .. p_rhs_tokens.count  
	LOOP 
		CASE 
		WHEN 	i < p_open_idx OR 
				i > p_close_idx 
		THEN 
			  v_alt_rule_rhs := CASE WHEN v_alt_rule_rhs IS NOT NULL THEN v_alt_rule_rhs||' ' END 
				||p_rhs_tokens(i)
				;
		WHEN i = p_open_idx
		THEN 
			-- round brackets excluded from new rule 
			-- inject new symbol 
			  v_alt_rule_rhs := CASE WHEN v_alt_rule_rhs IS NOT NULL THEN v_alt_rule_rhs||' ' END 
				|| v_new_symbol 
				;
		WHEN i = p_close_idx 
		THEN 
			NULL; 
			-- round brackets excluded from new rule 
		ELSE -- we expect bracketed tokens here 
		  v_child_rule_rhs := CASE WHEN v_child_rule_rhs IS NOT NULL THEN v_child_rule_rhs||' ' END 
				||p_rhs_tokens(i)
				;
		END CASE;
	END LOOP;
	-- alternative to p_rhs 
	v_return.extend ;
	v_return( v_return.last ) := parser_grammar_rule_simple_rec 
            ( lhs        => p_lhs
             ,rhs        => v_alt_rule_rhs
             ,lhs_root   => p_lhs_root
             ,subrule_no => 1 
             ,source     => p_source
            );
	-- 
	-- Child rule with bracketed content without bracket 
	v_return.extend ;
	v_return( v_return.last ) := parser_grammar_rule_simple_rec 
            ( lhs        => p_lhs||'_g'
             ,rhs        => v_child_rule_rhs
             ,lhs_root   => p_lhs_root
             ,subrule_no => 1 
             ,source     => p_source
            );
	-- 
	RETURN v_return;
END;
/