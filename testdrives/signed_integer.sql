VAR source_key	VARCHAR2 
VAR grammar 	VARCHAR2 
VAR package_name		VARCHAR2 
VAR test_compile_status	VARCHAR2 
VAR test_code_1			VARCHAR2 






SET SERVEROUTPUT on 

BEGIN 
	:source_key := upper( trim ( 'signed_integer' ) )
	;
	:package_name :=  upper( 'pkg_'||:source_key );
    DBMS_output.put_line( 'source_key: '||upper( :source_key ) );
	:grammar := q'[
# signed integer
sinteger ::= [ "+" | "-" ] digit { digit } ;
	]';
	--
	:test_code_1 := '-123';
END;
/

col package_name new_value package_name 
SELECT :package_name AS package_naME 
FROM dual
;

set linesize 200 
print :grammar 

SET SERVEROUTPUT off 
PROMPT converting grammar to rule atl_tokens 
BEGIN 
	pr_refresh_rat_of_grammar 
		( p_grammar 	=> :grammar 
		 ,p_source_key 	=> :source_key
		);
END;
/



PAUSE 		

PROMPT Generating code parser package 
DECLARE 	
	v_spec		CLOB; 
	v_body		CLOB; 
BEGIN 
	--
	v_spec := parser_grammar_gen. fn_get_parser_package_code ( 
        p_source => :source_key , p_package_name => :package_name 
        , p_spec_body_mask => 1
		, p_append_slash => 0 
        ) ;
    BEGIN 		
		EXECUTE IMMEDIATE v_spec; 
	EXCEPTION 
		WHEN OTHERS THEN 
			pck_std_log.info ( a_comp => 'TEST-DRIVE-WITH-PAUSE', a_text=> 'Exception on compiling SPEC code (code in next log entry): '||sqlerrm );
			pck_std_log.info_long ( a_comp => 'TEST-DRIVE-WITH-PAUSE', a_text=> v_spec);
			--
dbms_output.enable; 
DBMS_output.put_line ( 'v_spec: '||v_spec );
dbms_output.disable; 
			RAISE; 
	END ;
	--
	v_body := parser_grammar_gen. fn_get_parser_package_code ( 
        p_source => :source_key , p_package_name => :package_name 
        , p_spec_body_mask => 2 
		, p_append_slash => 0 
		, p_root_rule	=> 'sinteger' 
        ) ;
    BEGIN 		
		EXECUTE IMMEDIATE v_body; 
	EXCEPTION 
		WHEN OTHERS THEN 
			pck_std_log.info ( a_comp => 'TEST-DRIVE-WITH-PAUSE', a_text=> 'Exception on compiling BODY code (code in next log entry): '||sqlerrm );
			pck_std_log.info_long ( a_comp => 'TEST-DRIVE-WITH-PAUSE', a_text=> v_spec);
			--
			RAISE; 
	END ;
	--
END; 
/

PROMPT If no exception, package has been created or replace 
PRINT :package_name 

PAUSE 


SET SERVEROUTPUT ON SIZE 100000 
col spool_file new_value spool_file 
SELECT '"c:\users\Bon-Minh Lam\plsql_parser\test-generated-parser.txt"' AS spool_file 
FROM dual
;

spool &spool_file 

Prompt Grammar: 
print :grammar 

Prompt test_code_1: 
print :test_code_1 

PROMPT Testing code parser package 
DECLARE 
	vtab_lexer_token lexer_token_col;
	v_success	BOOLEAN; 
BEGIN 
	vtab_lexer_token := plsql_lexer. code_to_lang_tokens
		( pi_code => :test_code_1
		 ,pi_grammar_source => :source_key 
		);
	--
	&package_name..parse_main    
		( p_token_stream => vtab_lexer_token
		 ,po_success	 => v_success
		 );
	:test_compile_status := 'Test compile success: '|| case v_success WHEN TRUE THEN 'YES' ELSE 'NO' END ;
END;
/		
SPOOL OFF 

PROMPT ***********************************************************************
PROMPT Result spooled to &spool_file
PROMPT ***********************************************************************

PROMPT Test compile status
PRINT :test_compile_status 

