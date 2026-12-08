CREATE OR REPLACE PROCEDURE pr_get_innermost_bracket_pair 
(	p_input_tokens   	sys.odciVarchar2List
   ,po_type			OUT VARCHAR2 
   ,po_open_idx 	OUT NUMBER 
   ,po_close_idx 	OUT NUMBER 
) 
AS 
/* locate the position of the innermost pair of brackets in p_input_tokens, be they round, curly or square
	but open and close bracket must match in type.
	po_type is set to 
	* SQUARE_BRK  	if square brackets are first found 
	* ROUND_BRK  	if ROUND brackets are first found 
	* CURLY_BRK  	if CURLY brackets are first found 
	* NULL          if no pair is found 
	po_open_idx is the position of the open bracket 
	po_close_idx is the position of the close bracket 
*/
	co_round_left_ 	CONSTANT CHAR(1) := '(';
	co_round_right 	CONSTANT CHAR(1) := ')';
	co_squar_left_ 	CONSTANT CHAR(1) := '[';
	co_squar_right 	CONSTANT CHAR(1) := ']';
	co_curly_left_ 	CONSTANT CHAR(1) := '{';
	co_curly_right 	CONSTANT CHAR(1) := '}';
	--
	TYPE map_char_stats IS TABLE OF pls_integer INDEX BY VARCHAR2(10);
	-- 
	TYPE bracket_record IS RECORD 	
	( brk_type			CHAR(1) 
	 ,position			PLS_INTEGER 
	 ,depth				PLS_INTEGER 
	 );
	TYPE bracket_rec_type IS TABLE OF bracket_record;
	--
	v_symbol		VARCHAR2(4000 CHAR);
	v_char_count 		map_char_stats;
	--v_brk_depth 	map_char_stats;  -- 0 for close 1 for open 
	v_bracket_recs  bracket_rec_type := bracket_rec_type();
	v_open_bracket	CHAR(1);
	v_ix_champ			PLS_INTEGER;
	v_curr_deepest		PLS_INTEGER;
	v_innermost_open	PLS_INTEGER;
	v_innermost_close	PLS_INTEGER;
BEGIN 
    -- Initialize output parameters
    po_type      := NULL;
    po_open_idx  := NULL;
    po_close_idx := NULL;

    IF p_input_tokens IS NULL OR p_input_tokens.COUNT = 0 THEN
        RETURN;
    END IF;
	--v_brk_depth( co_round_left_ ) := 0;
	--v_brk_depth( co_round_right ) := 0;
	--v_brk_depth( co_squar_left_ ) := 0;
	-- 
	-- initialize char counters if GROUP BY query does not do it 
	v_char_count( co_round_left_ ) := 0;
	v_char_count( co_round_right ) := 0;
	v_char_count( co_squar_left_ ) := 0;
	v_char_count( co_squar_right ) := 0;
	v_char_count( co_curly_left_ ) := 0;
	v_char_count( co_curly_right ) := 0;
	-- sanity checks  Still NECESSARIY for no-bracket-condition even if we check the pairing strictly ! 
	FOR r_occ IN ( 
		SELECT 
			t.column_value bracket 
			, count(1) freq  
		FROM TABLE ( p_input_tokens ) t
		WHERE t.column_value IN 
			( co_round_left_, co_round_right 
			 ,co_squar_left_, co_squar_right
			 ,co_curly_left_, co_curly_right 
			)
		GROUP BY t.column_value 
	) LOOP 
		v_char_count( r_occ.bracket ) := r_occ.freq ; 
	END LOOP ;
	-- 
	IF 		v_char_count( co_round_left_ ) <> v_char_count( co_round_right )
		OR 	v_char_count( co_squar_left_ ) <> v_char_count( co_squar_right )
		OR 	v_char_count( co_curly_left_ ) <> v_char_count( co_curly_right )
	THEN 
		RAISE_APPLICATION_ERROR ( -20001, 
			'Occurrence of bracket does not match, found open / close for'
				||' round: '|| v_char_count( co_round_left_ )|| ' / ' || v_char_count( co_round_right )
				||' squar: '|| v_char_count( co_squar_left_ )|| ' / ' || v_char_count( co_squar_right )
				||' curly: '|| v_char_count( co_curly_left_ )|| ' / ' || v_char_count( co_curly_right )
			);
	END IF;
	--
	IF 		v_char_count( co_round_left_ ) = 0
		AND	v_char_count( co_squar_left_ ) = 0
		AND	v_char_count( co_curly_left_ ) = 0
	THEN 
		-- 
		RETURN; 
	END IF;
    -- determine open brackets 
	v_curr_deepest := 0;
	FOR i IN 1 .. p_input_tokens.count 
	LOOP 
		v_symbol := p_input_tokens(i);
		IF v_symbol IN ( co_round_left_, co_squar_left_, co_curly_left_ ) 
		THEN 
			v_curr_deepest := v_curr_deepest + 1;
			v_bracket_recs.extend; 
			v_bracket_recs ( v_bracket_recs.last ) := 
				bracket_record( brk_type => v_symbol , position=> i, depth => v_curr_deepest
				); 
			--v_brk_depth (v_symbol) := v_brk_depth (v_symbol) + 1;
		ELSIF v_symbol IN ( co_round_right, co_squar_right, co_curly_right ) 
		THEN 
			v_curr_deepest := v_curr_deepest - 1;
			--v_brk_depth	( v_symbol ) := v_brk_depth	( v_symbol )- 1 ;
		END IF;
	END LOOP; 
	-- 
	-- Find the first deepest open bracket 
	v_ix_champ 		:= NULL;
	v_curr_deepest 	:= 0;
	FOR i IN 1 .. v_bracket_recs.count  
	LOOP 
		IF v_bracket_recs( i ).depth >= v_curr_deepest
		THEN 
			v_curr_deepest := v_bracket_recs( i ).depth ;
			v_ix_champ := i;
		END IF;
	END LOOP ;
	-- 
	IF v_ix_champ IS NULL 
	THEN 
		RAISE_APPLICATION_ERROR( -20001, 'error '||$$psql_unit||':'||$$plsqp_line ); 	-- weird 
	END IF;
	-- 
	-- find the closing bracket 
	v_open_bracket 	:= v_bracket_recs( v_ix_champ ).brk_type;
	v_innermost_open:= v_bracket_recs( v_ix_champ ).position;
	FOR i IN v_innermost_open + 1 .. p_input_tokens.count  
	LOOP
		CASE v_open_bracket 
		WHEN co_round_left_
		THEN 
			IF p_input_tokens( i ) = co_round_right THEN 
				v_innermost_close := i;
			END IF;
		WHEN co_squar_left_
		THEN 
			IF p_input_tokens( i ) = co_squar_right THEN 
				v_innermost_close := i;
			END IF;
		WHEN co_curly_left_
		THEN 
			IF p_input_tokens( i ) = co_curly_right THEN 
				v_innermost_close := i;
			END IF;
		END CASE;
		-- 
		EXIT WHEN v_innermost_close IS NOT NULL;
	END LOOP;
	--
	IF v_innermost_close IS NULL 
	THEN 
		RAISE_APPLICATION_ERROR ( -20001, 'Found innermost open bracket as "'||v_open_bracket||'" but no matching close found!' );
	END IF;
	--
    -- Reset outputs to indicate no valid complete pair was found
    po_type      := 
		CASE v_open_bracket 
		WHEN co_round_left_ THEN 'ROUND_BRK'
		WHEN co_squar_left_ THEN 'SQUARE_BRK'
		WHEN co_curly_left_ THEN 'CURLY_BRK'
		END;
    po_open_idx  := v_innermost_open;
    po_close_idx := v_innermost_close;
END;
/   
