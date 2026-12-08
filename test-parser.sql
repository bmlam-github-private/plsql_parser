sta "C:\Users\Bon-Minh Lam\bmlam\my_tools_READONLY\extract_from_dba_source.sql" package_body plsql_lexer lam 

sta "C:\Users\Bon-Minh Lam\plsql_parser\supporting_objects\lam\packages\test-generated-parser.sql"

sta "C:\Users\Bon-Minh Lam\plsql_parser\scratch_pad\gemini_dynamic_generator.sql"

--rename parser_grammar_rules to parser_grammar_rule_ebnf
;

SELECT *
from log_table
order by id desc fetch first 100 rows only 
;
SELECT *
from long_log
order by id desc fetch first 100 rows only 
;
SELECT lhs, subrule_no, lhs_root, rhs, source 
fROM parser_grammar_rule_simple 
where 1=1
-- AND lower( lhs_root) = 'ora_select_statement'
 AND lower( source) = 'ora_select_statement'
order by lhs --, alt_no
;
select source, count(1)
from parser_alt_token 
where 1=1
  and source =  UPPER( 'sinteger' )
--  and regexp_like ( symbol, '^"[A-Z_]+"$' )
group by source
;
-- c_rules from parser_grammar_rule . fn_get_parser_package_code 
		WITH dist_lhs AS ( 
			SELECT DISTINCT lhs 
			FROM parser_alt_token 
			WHERE source = upper( trim( 'plsql_excluding_sql' ) ) 
		) 
		SELECT lhs 
			, parser_grammar_gen. fn_norm_as_proc_name ( p_input=> lhs ) lhs_procname 
			, row_number() OVER ( PARTITION BY NULL ORDER BY lhs ) 	as seq 
			, count(*) OVER ( PARTITION BY NULL ORDER BY lhs ) 		as tot 
		FROM dist_lhs
		ORDER BY lhs
;
-- c_alternatives from parser_grammar_rule . fn_get_parser_package_code 
        SELECT *
--        DISTINCT t1.symbol
        FROM parser_alt_token t1
        WHERE 1=1
--        and lhs = cp_lhs 
         AND source = upper( 'signed_integer' )
--         AND symbol like '<%>'
--  and ( lhs like '%statment%' or symbol like '%statement%' )
AND not exists ( select 1 from parser_alt_token t2 where t2.lhs = t1.symbol )         
--        ORDER BY null
--        , lhs,
--        alt_no
        ;
select 
*--json_arrayagg( json_object (*) ) 
from parser_alt_token 
where 1 = 1
  and source =  UPPER( 'ora_select_statement' )
--  and lhs like '<parameter_%'
  and lhs like 'select_statement'
--  and instr( symbol , 'express' ) > 0
--  and instr( lhs, 'express' ) > 0
order by lhs, alt_no, position
  ;

--update parser_alt_token set source = 'PLSQL_EXCLUDING_SQL'
;
WITH agg AS ( 
select t.*
    , count(1) over (partition by lhs, alt_no, position ) occ 
from parser_alt_token t
--from v_parser_alt_token
WHERE 1=1
--  and lower( lhs ) like '%%'
--  and lower( symbol) like '%decla%'
--  and source = upper( trim( 'PLSQL_EXCLUDING_SQL' ) ) 
--order by lhs, alt_no, position 
)
select * from agg where occ > 1 
;
SELECT t.*
, dbms_lob.getlength( content ) len 
from temp_clob t
where 1=1
;
insert into temp_clob ( remarks, content ) select 'mini_test', dbms_lob.substr( content, 1000 ) from temp_clob where remarks = 'plsql_excluding_SQL' 
;
select 
 length( t.rhs ) len_rhs
,t.*
from parser_grammar_rule_ebnf t
where 1=1
  and rhs like '%factor%'
--  and ( instr ( lower(lhs), 'expression>' ) > 0
--      or instr ( lower(rhs), '<expression>' ) > 0
--      )
--  and instr( comments, 'dedicated_to_expression ' ) > 0 
order by rule_id desc 
  ;
SELECT *
from parser_grammar_rule_ebnf
WHERE source = 'PLSQL_EXCLUDING_SQL'
;
select *
-- r.lhs, 
--t.*
--, length( t.content ) len 
--, dump( t.content ) dump 
from parser_grammar_rules r
--CROSS JOIN 
--table ( parser_grammar_gen.tokenize_rhs_refined ( r.rhs ) ) t
--where r.lhs = '<block>'
where 1=1
;
select *
from user_constraints 
where table_name = 'PARSER_TOKEN'
;
SELECT *
from table ( f_extract_tokens ( 
q'{
CREATE OR REPLACE FUNCTION f_extract_tokens (p_sql IN CLOB)
  RETURN parser_token_col 
  PIPELINED
IS
	c_typ_keyw_or_id	CONSTANT parser_token.token_type%TYPE := 'KEYWORD_OR_IDENT';
	c_typ_comm		CONSTANT parser_token.token_type%TYPE := 'COMMENT';
	c_typ_stm_e		CONSTANT parser_token.token_type%TYPE := 'STMT_END_SIGN';
	c_typ_l_br_r	CONSTANT parser_token.token_type%TYPE := 'LE_BR_RND';
	c_typ_l_br_sq	CONSTANT parser_token.token_type%TYPE := 'LE_BR_SQR';
	c_typ_op		CONSTANT parser_token.token_type%TYPE := 'OPERATOR';
	c_typ_num_lit	CONSTANT parser_token.token_type%TYPE := 'NUM_LITERAL';
	c_typ_r_br_r	CONSTANT parser_token.token_type%TYPE := 'RI_BR_RND';
	c_typ_r_br_sq	CONSTANT parser_token.token_type%TYPE := 'RI_BR_SQR';
	c_typ_str_lit	CONSTANT parser_token.token_type%TYPE := 'STR_LITERAL';
}' 
) )
order by tok_seq
;
select * 
from table ( parser_grammar_gen.tokenize_rhs_refined ( 'SELECT * | update table foo ";"' ) )
;
select f_gen_table_mockups( 'parser_grammar_rule_simple' ) 
from dual
;
   -- Rule 1: Expressions
--    ('<column_expression>', '<term> { ( "+" | "-" ) <term> }*'); 
    -- Rule 2: Terms
--    ('<term>', '<factor> { ( "*" | "/" ) <factor> }*');
    -- Rule 3: Factors
--    ('<factor>', 'identifier | literal | function_call | "(" <column_expression> ")"');

select * from table ( parser_rule_util. fn_1_ebnf_to_simple ( 
      p_lhs=> '<term>'
    , p_rhs=> '<factor> { ( "*" | "/" ) <factor> }*'
    , p_source => 'manual_test' ) )
;
set serveroutput on 

WITH grama AS ( 
    SELECT :content txt 
--    FROM temp_clob     WHERE upper("REMARKS") = upper(:source)
    FROM dual 
)
SELECT t.*
FROM grama 
CROSS JOIN 
    --TABLE ( parser_rule_util. fn_ebnf_clob_to_simple (  , p_source => :source 
--
--    TABLE ( f_grammar_2_simple_rules    ( p_grammar =>         grama.txt --    , p_source_key => :source 
    TABLE ( f_1_ebnf_to_simple_rules (p_source => :source 
            , p_lhs => 'signed_integer'
                , p_rhs => '[ "+" | "-" ] digit { digit } ' 
     ) ) t
order by lhs_root, lhs, subrule_no    
     ;
SELECT *
FROM TABLE ( 
 f_1_ebnf_to_simple_rules(
						  p_lhs			=> 'high_level_select_stmt'
						 ,p_source		=> 'TEST'
						 --,p_rhs       	=> '[with_clause] query_block { set_operator  query_block} [ order_by_clause ] [for_update_clause]' 
						 ,p_rhs       	=> '[with_clause] query_block  { set_operator  query_block} ' 
					 )
                     )
ORDER BY lhs, subrule_no                     
;
SELECT *
FROM TABLE ( 
 f_1_ebnf_to_simple_rules(
						  p_lhs			=> 'high_level_select_stmt'
						 ,p_source		=> 'TEST'
						 ,p_rhs       	=> ' query_block { set_operator  query_block}' 
					 )
                     )
ORDER BY lhs, subrule_no                     
;
--declare x clob; BEGIN 
    select parser_grammar_gen. fn_get_parser_package_code ( 
--        p_source => 'PLSQL_EXCLUDING_SQL' 
        p_source => 'VARIABLE_DECLARATION' , p_package_name => 'MINI_PARSER' 
        , p_spec_body_mask => 0
        ) 
--    into x 
    from dual
    ;
--END;
--/

-- result of lexer 
SELECT * 
    FROM TABLE ( 
        plsql_lexer.tokenize_code ( 
       'DECLARE
       v_msg VARCHAR2(100) := q''!It''s a "Q" string delimiter block!''; -- inline comment
       v_num NUMBER := 123.45;
     BEGIN
       /* Multi line block 
          evaluation check */
       IF v_num <> 0 THEN
          DBMS_OUTPUT.PUT_LINE(v_msg);
       END IF;
     END;'
     ||'/*'||rpad( '.', 500, '.' )||'*/'
     ) )
;

select *
FROM parser_grammar_rule_log
;
-- trasient result of fn_grammar_clob_to_rule_tokens
set serveroutput on 
SELECT *
FROM TABLE( parser_rule_util. FN_EBNF_CLOB_TO_SIMPLE (	q'{
#  Top-level rule
<expression>           ::= <logical_and_expr> { "OR" <logical_and_expr> }
<logical_and_expr>     ::= <logical_not_expr> { "AND" <logical_not_expr> }
<logical_not_expr>     ::= [ "NOT" ] <relational_expr>
# Relational operations now consume scalar expressions instead of top-level <expression> 
<relational_expr>      ::= <additive_expr> [ <relational_op> <additive_expr> | <is_null_op> | <between_op> | <in_op> | <like_op> ]
# IN list uses scalar/additive expression instead of full <expression> 
<in_op>                ::= [ "NOT" ] "IN" "(" ( <additive_expr> { "," <additive_expr> } | <subquery> ) ")"
# Function arguments use scalar/additive expressions or explicitly parenthesized expressions 
<variable_or_function> ::= <identifier> [ "(" [ <additive_expr> { "," <additive_expr> } ] ")" ]	}' 
    , p_source => upper( 'variable_declartion' )
    ) )
    ;

set serveroutput on -- to debug fn_1_ebnf_to_simple
declare x parser_grammar_rule_simple_col;
begin 
    x := parser_rule_util.fn_1_ebnf_to_simple ( p_lhs=> '<expression>', p_rhs=> '<logical_and_expr> { "OR" <logical_and_expr> }' , P_source=> 'basic_test' ) ;
end;
/

select * 
from table ( parser_rule_util.fn_1_ebnf_to_simple ( p_lhs=> 'plsql_block', p_rhs=> '[ "DECLARE" declarations ] "BEGIN" statements ("EXCEPTION" exception_handlers+) "END" [block_name] ";"' , P_source=> 'basic_test' ) )
;
select * 
from table ( parser_rule_util.fn_1_ebnf_to_simple ( p_lhs=> '<expression>', p_rhs=> '<logical_and_expr> { "OR" <logical_and_expr> }' , P_source=> 'basic_test' ) )
order by subrule_no 
;
WITH test_cases AS ( 
    SELECT 'xx' str, '.' bracket , 0 expected from dual where 1=0
    UNION ALL SELECT 'a ( b )',     '(' ,   3   from dual 
    UNION ALL SELECT 'a "(" b )',   '(',    0   from dual 
    UNION ALL SELECT 'a ( b ")"',   ')',    0   from dual 
    UNION ALL SELECT 'a ( b ")" )', ')',    11  from dual 
    UNION ALL SELECT 'a [ b "]" ]', ']',    11  from dual 
) 
SELECT tc.*
, parser_rule_util.find_non_quoted_bracket ( p_bracket=> tc.bracket, p_string=> tc.str ) as res_gotten 
FROM test_cases tc 
;
-- list of brackets 
WITH test_cases AS ( 
    SELECT 'xx' str, '.' brackets , 0 expected from dual where 1=0
    UNION ALL SELECT 'a ( b )',     '[(' ,   3   from dual 
    UNION ALL SELECT 'a "(" b )',   '(}',    0   from dual 
    UNION ALL SELECT 'a ( b ")"',   '{}',    0   from dual 
    UNION ALL SELECT 'a ( b ")" )', ')]',   11   from dual 
    UNION ALL SELECT 'a "]" b "]" ]',']',   13   from dual 
) 
SELECT tc.*
, parser_rule_util.find_non_quoted_bracket_in_list ( p_bracket_list=> tc.brackets, p_string=> tc.str ) as res_gotten 
FROM test_cases tc 
;







DECLARE  
 v_source_key VARCHar2( 100 ) := upper( trim ('test_simple_expression' ) )
    ;
 v_grammar CLOB := q'[
# Main Expression Structure 
expression     ::= term { ( "+" | "-" ) term } ;
# Terms handle multiplication and division (higher precedence) 
term           ::= factor { ( "*" | "/" ) factor } ;
# Factors handle unary signs, parentheses, variables, and numbers (highest precedence) 
factor         ::= [ "+" | "-" ] ( number_literal | variable | "(" expression ")" ) ;
	]';
BEGIN 
	pr_refresh_rat_of_grammar 
		( p_grammar 	=> v_grammar 
		 ,p_source_key 	=> v_source_key
		);
END;
/
