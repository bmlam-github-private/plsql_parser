SET SERVEROUTPUT ON SIZE UNLIMITED;









DECLARE
    v_results parser_grammar_rule_simple_col;
	v_case_nr NUMBER := 0;
    
    PROCEDURE run_test 
    ( p_test_name  VARCHAR2
     ,p_lhs        VARCHAR2
     ,p_lhs_root   VARCHAR2
     ,p_open_idx   NUMBER DEFAULT NULL 
     ,p_clos_idx   NUMBER DEFAULT NULL  
     ,p_tokens     sys.odciVarchar2List
    ) IS
		v_input_rhs Varchar2( 4000 );
    BEGIN
		v_case_nr := v_case_nr + 1;
		-- 
		SELECT listagg( column_value, ' ' ) WITHIN GROUP ( ORDER BY rownum )
		INTO v_input_rhs 
		FROM TABLE ( p_tokens )
		;
        dbms_output.put_line('--------------------------------------------------');
        dbms_output.put_line('TEST CASE: ' || v_case_nr||' '||p_test_name);
        dbms_output.put_line('Input RHS : ' || v_input_rhs);
        dbms_output.put_line('--------------------------------------------------');
        
        v_results :=  f_ebnf_flatten_optional 
				( p_lhs			=> p_lhs 
				 ,p_lhs_root	=> p_lhs_root 
				 ,p_rhs_tokens	=> p_tokens 
				 ,p_open_idx	=> p_open_idx
				 ,p_close_idx	=> p_clos_idx 
				 --,p_source  VARCHAR2 DEFAULT 'DUMMY'
				) ;
                     
        IF v_results.COUNT = 0 THEN
            dbms_output.put_line('Result: (No rows returned)');
        ELSE
            FOR i IN 1..v_results.COUNT LOOP
                dbms_output.put_line(
                    'Row ' || i || ': ' || ' Subrule=' || v_results(i).subrule_no ||chr(10)
                    ||'  LHS=' || v_results(i).lhs ||chr(10)
                    ||'  RHS=' || v_results(i).rhs ||chr(10)
                    --'Root=' || v_results(i).lhs_root || ' | ' ||
                );
            END LOOP;
        END IF;
        dbms_output.put_line(CHR(10));
    END run_test;
BEGIN
    -- 
    run_test(
        p_test_name => 'optional sign rhs fully in brackets',
        p_lhs       => 'opt_sign',
        p_lhs_root  => 'stmt_root',
        p_open_idx  => 1,
        p_clos_idx  => 5,
        p_tokens    => sys.odciVarchar2List('[', '"+"',  '|',  '"-"', ']' )
    );
    -- 
    run_test(
        p_test_name => 'optional sign with head',
        p_lhs       => 'opt_sign',
        p_lhs_root  => 'stmt_root',
        p_open_idx  => 2,
        p_clos_idx  => 6,
        p_tokens    => sys.odciVarchar2List('Head', '[', '"+"',  '|',  '"-"', ']' )
    );
	--
    run_test(
        p_test_name => 'optional sign with tail',
        p_lhs       => 'opt_sign',
        p_lhs_root  => 'stmt_root',
        p_open_idx  => 1,
        p_clos_idx  => 5,
        p_tokens    => sys.odciVarchar2List(  '[', '"+"',  '|',  '"-"', ']', 'Tail' )
    );
	--
    run_test(
        p_test_name => 'Integer with optional sign',
        p_lhs       => 'integer',
        p_lhs_root  => 'stmt_root',
        p_open_idx  => 1,
        p_clos_idx  => 5,
        p_tokens    => sys.odciVarchar2List('[', '"+"',  '|',  '"-"', ']', 'digit', '{', 'digit', '}')
    );
    -- 
    run_test(
         p_test_name => 'No pipes within brackets'
        ,p_lhs       => 'no_pipes'
        ,p_lhs_root  => 'stmt_root'
        ,p_open_idx  => 2
        ,p_clos_idx  => 5
        ,p_tokens    => sys.odciVarchar2List('head', '[', 'A',  'B', ']', 'c')
    );
    -- 
    run_test(
         p_test_name => 'No pipes within brackets No header '
        ,p_lhs       => 'no_pipes'
        ,p_lhs_root  => 'stmt_root'
        ,p_open_idx  => 1
        ,p_clos_idx  => 4
        ,p_tokens    => sys.odciVarchar2List( '[', 'A',  'B', ']', 'c')
    );
    -- 
    run_test(
         p_test_name => 'No pipes within brackets No Tail '
        ,p_lhs       => 'no_pipes'
        ,p_lhs_root  => 'stmt_root'
        ,p_open_idx  => 2
        ,p_clos_idx  => 5
        ,p_tokens    => sys.odciVarchar2List( 'head', '[', 'A',  'B', ']')
    );
if false then 
    -- 
    run_test(
        p_test_name => 'Wrong bracket pair',
        p_lhs       => 'arg_list',
        p_lhs_root  => 'arg_list',
        p_tokens    => sys.odciVarchar2List('expression', '{', 'expression', '}')
    );
end if;
--
END;
/