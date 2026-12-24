#ifdef ___LINKER_INFO
; File: "shim.c", produced by Gambit v4.9.7
(
409007
(C)
"shim"
("shim")
()
(("shim"))
( #|*/"*/"symbols|#
"%read"
"%trap"
"%write"
"*"
"+"
"-"
"->fl"
"/"
"<"
"<="
"="
">"
">="
"absent"
"apply"
"arity"
"bitwise-and"
"bitwise-or"
"bitwise-xor"
"bound?"
"byte-ref"
"byte-set!"
"call"
"fields"
"fix?"
"fixnum->flonum"
"flfloor"
"flonum->fixnum"
"flonum-high"
"flonum-low"
"flsqrt"
"fxdiv"
"index?"
"make-flonum"
"make-rec"
"make-string"
"num?"
"op*"
"op+"
"op-"
"overflow"
"port"
"quotient"
"range?"
"rec"
"rec-copy"
"rec-fields"
"rec-fields-set"
"rec-fields-set!"
"rec?"
"remainder"
"shift-left"
"shift-right"
"shim"
"shim#"
"string-copy!"
"string-hash"
"string=?"
"symbol-name"
"translate"
"trap"
"u#%clock"
"u#%close"
"u#%closure-parts"
"u#%dynamic"
"u#%exit"
"u#%open"
"u#%read"
"u#%record"
"u#%record-ref"
"u#%record-set!"
"u#%record?"
"u#%set-dynamic!"
"u#%thread"
"u#%write"
"u#*"
"u#+"
"u#-"
"u#/"
"u#<"
"u#<="
"u#="
"u#>"
"u#>="
"u#apply"
"u#bitwise-and"
"u#bitwise-or"
"u#bitwise-xor"
"u#byte-ref"
"u#byte-set!"
"u#call/cc"
"u#eof-object"
"u#fixnum->flonum"
"u#fixnum?"
"u#flfloor"
"u#flonum->fixnum"
"u#flonum-high"
"u#flonum-low"
"u#flonum?"
"u#flsqrt"
"u#make-flonum"
"u#make-string"
"u#quotient"
"u#record?"
"u#remainder"
"u#set-symbol-value!"
"u#shift-left"
"u#shift-right"
"u#string-copy!"
"u#string-hash"
"u#string=?"
"u#symbol-bound?"
"u#symbol-hash"
"u#symbol-name"
"u#symbol-value"
"u#wrap*"
"u#wrap+"
"u#wrap-"
"unbound"
"unknown"
"user-var"
"with-traps"
"wrap*"
"wrap+"
"wrap-"
) #|*/"*/"symbols|#
( #|*/"*/"keywords|#
"path"
"permissions"
) #|*/"*/"keywords|#
( #|*/"*/"globals-s-d|#
"##type-1-rec"
"absent"
"dynamic"
"fix?"
"op*"
"op+"
"op-"
"port"
"ports"
"range?"
"rec-fields"
"shim#"
"translate"
"trap"
"trap-var"
"u#string-hash"
"u#symbol-bound?"
"u#symbol-name"
"user-var"
) #|*/"*/"globals-s-d|#
( #|*/"*/"globals-s-nd|#
"->fl"
"bound?"
"fxdiv"
"index?"
"make-rec"
"max-fix"
"num?"
"rec-copy"
"rec-fields-set"
"rec-fields-set!"
"rec?"
"u#%clock"
"u#%close"
"u#%closure-parts"
"u#%dynamic"
"u#%exit"
"u#%open"
"u#%read"
"u#%record"
"u#%record-ref"
"u#%record-set!"
"u#%record?"
"u#%set-dynamic!"
"u#%thread"
"u#%write"
"u#*"
"u#+"
"u#-"
"u#/"
"u#<"
"u#<="
"u#="
"u#>"
"u#>="
"u#apply"
"u#bitwise-and"
"u#bitwise-or"
"u#bitwise-xor"
"u#byte-ref"
"u#byte-set!"
"u#call/cc"
"u#car"
"u#cdr"
"u#char->integer"
"u#char?"
"u#cons"
"u#eof-object"
"u#eq?"
"u#fixnum->flonum"
"u#fixnum?"
"u#flfloor"
"u#flonum->fixnum"
"u#flonum-high"
"u#flonum-low"
"u#flonum?"
"u#flsqrt"
"u#integer->char"
"u#make-flonum"
"u#make-string"
"u#make-symbol"
"u#make-vector"
"u#null?"
"u#pair?"
"u#procedure?"
"u#quotient"
"u#record?"
"u#remainder"
"u#set-car!"
"u#set-cdr!"
"u#set-symbol-value!"
"u#shift-left"
"u#shift-right"
"u#string->symbol"
"u#string-copy!"
"u#string-length"
"u#string=?"
"u#string?"
"u#symbol-hash"
"u#symbol-value"
"u#symbol?"
"u#vector"
"u#vector-length"
"u#vector-ref"
"u#vector-set!"
"u#vector?"
"u#void"
"u#wrap*"
"u#wrap+"
"u#wrap-"
"with-traps"
) #|*/"*/"globals-s-nd|#
( #|*/"*/"globals-ns|#
"##append"
"##apply"
"##call-with-current-continuation"
"##direct-structure-set"
"##exit"
"##force-output"
"##length"
"##list->vector"
"##list?"
"##make-global-var"
"##make-string"
"##make-u8vector"
"##max-fixnum"
"##newline1"
"##procedure-name"
"##stderr-port"
"##stdin-port"
"##stdout-port"
"##string->symbol"
"##string->uninterned-symbol"
"##string-append"
"##string=?"
"##structure-copy"
"##substring"
"##substring-move!"
"##symbol->string"
"##type-type"
"##vector->list"
"##write"
"car"
"cdr"
"char->integer"
"char?"
"close-port"
"cons"
"current-time"
"display-exception"
"divide-by-zero-exception-arguments"
"divide-by-zero-exception-procedure"
"divide-by-zero-exception?"
"eq?"
"error"
"force-output"
"integer->char"
"make-vector"
"nonprocedure-operator-exception-arguments"
"nonprocedure-operator-exception-operator"
"nonprocedure-operator-exception?"
"null?"
"open-input-file"
"open-output-file"
"pair?"
"procedure?"
"range-exception-arguments"
"range-exception-procedure"
"range-exception?"
"read-subu8vector"
"set-car!"
"set-cdr!"
"string->symbol"
"string->uninterned-symbol"
"string-length"
"string?"
"symbol?"
"time->seconds"
"type-exception-arguments"
"type-exception-procedure"
"type-exception?"
"unbound-global-exception-variable"
"unbound-global-exception?"
"vector"
"vector-length"
"vector-ref"
"vector-set!"
"vector?"
"void"
"with-exception-catcher"
"with-exception-handler"
"write-subu8vector"
"wrong-number-of-arguments-exception-arguments"
"wrong-number-of-arguments-exception-procedure"
"wrong-number-of-arguments-exception?"
) #|*/"*/"globals-ns|#
( #|*/"*/"meta-info|#
) #|*/"*/"meta-info|#
)
#else
#define ___VERSION 409007
#define ___MODULE_NAME "shim"
#define ___LINKER_ID ___LNK_shim_2e_o1
#define ___MH_PROC ___H_shim
#define ___SCRIPT_LINE 0
#define ___SYMCOUNT 125
#define ___KEYCOUNT 2
#define ___GLOCOUNT 191
#define ___SUPCOUNT 109
#define ___SUBCOUNT 10
#define ___LBLCOUNT 455
#define ___OFDCOUNT 1
#define ___MODDESCR ___REF_SUB(7)
#include "gambit.h"

___NEED_SYM(___S__25_read)
___NEED_SYM(___S__25_trap)
___NEED_SYM(___S__25_write)
___NEED_SYM(___S__2a_)
___NEED_SYM(___S__2b_)
___NEED_SYM(___S__2d_)
___NEED_SYM(___S__2d__3e_fl)
___NEED_SYM(___S__2f_)
___NEED_SYM(___S__3c_)
___NEED_SYM(___S__3c__3d_)
___NEED_SYM(___S__3d_)
___NEED_SYM(___S__3e_)
___NEED_SYM(___S__3e__3d_)
___NEED_SYM(___S_absent)
___NEED_SYM(___S_apply)
___NEED_SYM(___S_arity)
___NEED_SYM(___S_bitwise_2d_and)
___NEED_SYM(___S_bitwise_2d_or)
___NEED_SYM(___S_bitwise_2d_xor)
___NEED_SYM(___S_bound_3f_)
___NEED_SYM(___S_byte_2d_ref)
___NEED_SYM(___S_byte_2d_set_21_)
___NEED_SYM(___S_call)
___NEED_SYM(___S_fields)
___NEED_SYM(___S_fix_3f_)
___NEED_SYM(___S_fixnum_2d__3e_flonum)
___NEED_SYM(___S_flfloor)
___NEED_SYM(___S_flonum_2d__3e_fixnum)
___NEED_SYM(___S_flonum_2d_high)
___NEED_SYM(___S_flonum_2d_low)
___NEED_SYM(___S_flsqrt)
___NEED_SYM(___S_fxdiv)
___NEED_SYM(___S_index_3f_)
___NEED_SYM(___S_make_2d_flonum)
___NEED_SYM(___S_make_2d_rec)
___NEED_SYM(___S_make_2d_string)
___NEED_SYM(___S_num_3f_)
___NEED_SYM(___S_op_2a_)
___NEED_SYM(___S_op_2b_)
___NEED_SYM(___S_op_2d_)
___NEED_SYM(___S_overflow)
___NEED_SYM(___S_port)
___NEED_SYM(___S_quotient)
___NEED_SYM(___S_range_3f_)
___NEED_SYM(___S_rec)
___NEED_SYM(___S_rec_2d_copy)
___NEED_SYM(___S_rec_2d_fields)
___NEED_SYM(___S_rec_2d_fields_2d_set)
___NEED_SYM(___S_rec_2d_fields_2d_set_21_)
___NEED_SYM(___S_rec_3f_)
___NEED_SYM(___S_remainder)
___NEED_SYM(___S_shift_2d_left)
___NEED_SYM(___S_shift_2d_right)
___NEED_SYM(___S_shim)
___NEED_SYM(___S_shim_23_)
___NEED_SYM(___S_string_2d_copy_21_)
___NEED_SYM(___S_string_2d_hash)
___NEED_SYM(___S_string_3d__3f_)
___NEED_SYM(___S_symbol_2d_name)
___NEED_SYM(___S_translate)
___NEED_SYM(___S_trap)
___NEED_SYM(___S_u_23__25_clock)
___NEED_SYM(___S_u_23__25_close)
___NEED_SYM(___S_u_23__25_closure_2d_parts)
___NEED_SYM(___S_u_23__25_dynamic)
___NEED_SYM(___S_u_23__25_exit)
___NEED_SYM(___S_u_23__25_open)
___NEED_SYM(___S_u_23__25_read)
___NEED_SYM(___S_u_23__25_record)
___NEED_SYM(___S_u_23__25_record_2d_ref)
___NEED_SYM(___S_u_23__25_record_2d_set_21_)
___NEED_SYM(___S_u_23__25_record_3f_)
___NEED_SYM(___S_u_23__25_set_2d_dynamic_21_)
___NEED_SYM(___S_u_23__25_thread)
___NEED_SYM(___S_u_23__25_write)
___NEED_SYM(___S_u_23__2a_)
___NEED_SYM(___S_u_23__2b_)
___NEED_SYM(___S_u_23__2d_)
___NEED_SYM(___S_u_23__2f_)
___NEED_SYM(___S_u_23__3c_)
___NEED_SYM(___S_u_23__3c__3d_)
___NEED_SYM(___S_u_23__3d_)
___NEED_SYM(___S_u_23__3e_)
___NEED_SYM(___S_u_23__3e__3d_)
___NEED_SYM(___S_u_23_apply)
___NEED_SYM(___S_u_23_bitwise_2d_and)
___NEED_SYM(___S_u_23_bitwise_2d_or)
___NEED_SYM(___S_u_23_bitwise_2d_xor)
___NEED_SYM(___S_u_23_byte_2d_ref)
___NEED_SYM(___S_u_23_byte_2d_set_21_)
___NEED_SYM(___S_u_23_call_2f_cc)
___NEED_SYM(___S_u_23_eof_2d_object)
___NEED_SYM(___S_u_23_fixnum_2d__3e_flonum)
___NEED_SYM(___S_u_23_fixnum_3f_)
___NEED_SYM(___S_u_23_flfloor)
___NEED_SYM(___S_u_23_flonum_2d__3e_fixnum)
___NEED_SYM(___S_u_23_flonum_2d_high)
___NEED_SYM(___S_u_23_flonum_2d_low)
___NEED_SYM(___S_u_23_flonum_3f_)
___NEED_SYM(___S_u_23_flsqrt)
___NEED_SYM(___S_u_23_make_2d_flonum)
___NEED_SYM(___S_u_23_make_2d_string)
___NEED_SYM(___S_u_23_quotient)
___NEED_SYM(___S_u_23_record_3f_)
___NEED_SYM(___S_u_23_remainder)
___NEED_SYM(___S_u_23_set_2d_symbol_2d_value_21_)
___NEED_SYM(___S_u_23_shift_2d_left)
___NEED_SYM(___S_u_23_shift_2d_right)
___NEED_SYM(___S_u_23_string_2d_copy_21_)
___NEED_SYM(___S_u_23_string_2d_hash)
___NEED_SYM(___S_u_23_string_3d__3f_)
___NEED_SYM(___S_u_23_symbol_2d_bound_3f_)
___NEED_SYM(___S_u_23_symbol_2d_hash)
___NEED_SYM(___S_u_23_symbol_2d_name)
___NEED_SYM(___S_u_23_symbol_2d_value)
___NEED_SYM(___S_u_23_wrap_2a_)
___NEED_SYM(___S_u_23_wrap_2b_)
___NEED_SYM(___S_u_23_wrap_2d_)
___NEED_SYM(___S_unbound)
___NEED_SYM(___S_unknown)
___NEED_SYM(___S_user_2d_var)
___NEED_SYM(___S_with_2d_traps)
___NEED_SYM(___S_wrap_2a_)
___NEED_SYM(___S_wrap_2b_)
___NEED_SYM(___S_wrap_2d_)

___NEED_KEY(___K_path)
___NEED_KEY(___K_permissions)

___NEED_GLO(___G__23__23_append)
___NEED_GLO(___G__23__23_apply)
___NEED_GLO(___G__23__23_call_2d_with_2d_current_2d_continuation)
___NEED_GLO(___G__23__23_direct_2d_structure_2d_set)
___NEED_GLO(___G__23__23_exit)
___NEED_GLO(___G__23__23_force_2d_output)
___NEED_GLO(___G__23__23_length)
___NEED_GLO(___G__23__23_list_2d__3e_vector)
___NEED_GLO(___G__23__23_list_3f_)
___NEED_GLO(___G__23__23_make_2d_global_2d_var)
___NEED_GLO(___G__23__23_make_2d_string)
___NEED_GLO(___G__23__23_make_2d_u8vector)
___NEED_GLO(___G__23__23_max_2d_fixnum)
___NEED_GLO(___G__23__23_newline1)
___NEED_GLO(___G__23__23_procedure_2d_name)
___NEED_GLO(___G__23__23_stderr_2d_port)
___NEED_GLO(___G__23__23_stdin_2d_port)
___NEED_GLO(___G__23__23_stdout_2d_port)
___NEED_GLO(___G__23__23_string_2d__3e_symbol)
___NEED_GLO(___G__23__23_string_2d__3e_uninterned_2d_symbol)
___NEED_GLO(___G__23__23_string_2d_append)
___NEED_GLO(___G__23__23_string_3d__3f_)
___NEED_GLO(___G__23__23_structure_2d_copy)
___NEED_GLO(___G__23__23_substring)
___NEED_GLO(___G__23__23_substring_2d_move_21_)
___NEED_GLO(___G__23__23_symbol_2d__3e_string)
___NEED_GLO(___G__23__23_type_2d_1_2d_rec)
___NEED_GLO(___G__23__23_type_2d_type)
___NEED_GLO(___G__23__23_vector_2d__3e_list)
___NEED_GLO(___G__23__23_write)
___NEED_GLO(___G__2d__3e_fl)
___NEED_GLO(___G_absent)
___NEED_GLO(___G_bound_3f_)
___NEED_GLO(___G_car)
___NEED_GLO(___G_cdr)
___NEED_GLO(___G_char_2d__3e_integer)
___NEED_GLO(___G_char_3f_)
___NEED_GLO(___G_close_2d_port)
___NEED_GLO(___G_cons)
___NEED_GLO(___G_current_2d_time)
___NEED_GLO(___G_display_2d_exception)
___NEED_GLO(___G_divide_2d_by_2d_zero_2d_exception_2d_arguments)
___NEED_GLO(___G_divide_2d_by_2d_zero_2d_exception_2d_procedure)
___NEED_GLO(___G_divide_2d_by_2d_zero_2d_exception_3f_)
___NEED_GLO(___G_dynamic)
___NEED_GLO(___G_eq_3f_)
___NEED_GLO(___G_error)
___NEED_GLO(___G_fix_3f_)
___NEED_GLO(___G_force_2d_output)
___NEED_GLO(___G_fxdiv)
___NEED_GLO(___G_index_3f_)
___NEED_GLO(___G_integer_2d__3e_char)
___NEED_GLO(___G_make_2d_rec)
___NEED_GLO(___G_make_2d_vector)
___NEED_GLO(___G_max_2d_fix)
___NEED_GLO(___G_nonprocedure_2d_operator_2d_exception_2d_arguments)
___NEED_GLO(___G_nonprocedure_2d_operator_2d_exception_2d_operator)
___NEED_GLO(___G_nonprocedure_2d_operator_2d_exception_3f_)
___NEED_GLO(___G_null_3f_)
___NEED_GLO(___G_num_3f_)
___NEED_GLO(___G_op_2a_)
___NEED_GLO(___G_op_2b_)
___NEED_GLO(___G_op_2d_)
___NEED_GLO(___G_open_2d_input_2d_file)
___NEED_GLO(___G_open_2d_output_2d_file)
___NEED_GLO(___G_pair_3f_)
___NEED_GLO(___G_port)
___NEED_GLO(___G_ports)
___NEED_GLO(___G_procedure_3f_)
___NEED_GLO(___G_range_2d_exception_2d_arguments)
___NEED_GLO(___G_range_2d_exception_2d_procedure)
___NEED_GLO(___G_range_2d_exception_3f_)
___NEED_GLO(___G_range_3f_)
___NEED_GLO(___G_read_2d_subu8vector)
___NEED_GLO(___G_rec_2d_copy)
___NEED_GLO(___G_rec_2d_fields)
___NEED_GLO(___G_rec_2d_fields_2d_set)
___NEED_GLO(___G_rec_2d_fields_2d_set_21_)
___NEED_GLO(___G_rec_3f_)
___NEED_GLO(___G_set_2d_car_21_)
___NEED_GLO(___G_set_2d_cdr_21_)
___NEED_GLO(___G_shim_23_)
___NEED_GLO(___G_string_2d__3e_symbol)
___NEED_GLO(___G_string_2d__3e_uninterned_2d_symbol)
___NEED_GLO(___G_string_2d_length)
___NEED_GLO(___G_string_3f_)
___NEED_GLO(___G_symbol_3f_)
___NEED_GLO(___G_time_2d__3e_seconds)
___NEED_GLO(___G_translate)
___NEED_GLO(___G_trap)
___NEED_GLO(___G_trap_2d_var)
___NEED_GLO(___G_type_2d_exception_2d_arguments)
___NEED_GLO(___G_type_2d_exception_2d_procedure)
___NEED_GLO(___G_type_2d_exception_3f_)
___NEED_GLO(___G_u_23__25_clock)
___NEED_GLO(___G_u_23__25_close)
___NEED_GLO(___G_u_23__25_closure_2d_parts)
___NEED_GLO(___G_u_23__25_dynamic)
___NEED_GLO(___G_u_23__25_exit)
___NEED_GLO(___G_u_23__25_open)
___NEED_GLO(___G_u_23__25_read)
___NEED_GLO(___G_u_23__25_record)
___NEED_GLO(___G_u_23__25_record_2d_ref)
___NEED_GLO(___G_u_23__25_record_2d_set_21_)
___NEED_GLO(___G_u_23__25_record_3f_)
___NEED_GLO(___G_u_23__25_set_2d_dynamic_21_)
___NEED_GLO(___G_u_23__25_thread)
___NEED_GLO(___G_u_23__25_write)
___NEED_GLO(___G_u_23__2a_)
___NEED_GLO(___G_u_23__2b_)
___NEED_GLO(___G_u_23__2d_)
___NEED_GLO(___G_u_23__2f_)
___NEED_GLO(___G_u_23__3c_)
___NEED_GLO(___G_u_23__3c__3d_)
___NEED_GLO(___G_u_23__3d_)
___NEED_GLO(___G_u_23__3e_)
___NEED_GLO(___G_u_23__3e__3d_)
___NEED_GLO(___G_u_23_apply)
___NEED_GLO(___G_u_23_bitwise_2d_and)
___NEED_GLO(___G_u_23_bitwise_2d_or)
___NEED_GLO(___G_u_23_bitwise_2d_xor)
___NEED_GLO(___G_u_23_byte_2d_ref)
___NEED_GLO(___G_u_23_byte_2d_set_21_)
___NEED_GLO(___G_u_23_call_2f_cc)
___NEED_GLO(___G_u_23_car)
___NEED_GLO(___G_u_23_cdr)
___NEED_GLO(___G_u_23_char_2d__3e_integer)
___NEED_GLO(___G_u_23_char_3f_)
___NEED_GLO(___G_u_23_cons)
___NEED_GLO(___G_u_23_eof_2d_object)
___NEED_GLO(___G_u_23_eq_3f_)
___NEED_GLO(___G_u_23_fixnum_2d__3e_flonum)
___NEED_GLO(___G_u_23_fixnum_3f_)
___NEED_GLO(___G_u_23_flfloor)
___NEED_GLO(___G_u_23_flonum_2d__3e_fixnum)
___NEED_GLO(___G_u_23_flonum_2d_high)
___NEED_GLO(___G_u_23_flonum_2d_low)
___NEED_GLO(___G_u_23_flonum_3f_)
___NEED_GLO(___G_u_23_flsqrt)
___NEED_GLO(___G_u_23_integer_2d__3e_char)
___NEED_GLO(___G_u_23_make_2d_flonum)
___NEED_GLO(___G_u_23_make_2d_string)
___NEED_GLO(___G_u_23_make_2d_symbol)
___NEED_GLO(___G_u_23_make_2d_vector)
___NEED_GLO(___G_u_23_null_3f_)
___NEED_GLO(___G_u_23_pair_3f_)
___NEED_GLO(___G_u_23_procedure_3f_)
___NEED_GLO(___G_u_23_quotient)
___NEED_GLO(___G_u_23_record_3f_)
___NEED_GLO(___G_u_23_remainder)
___NEED_GLO(___G_u_23_set_2d_car_21_)
___NEED_GLO(___G_u_23_set_2d_cdr_21_)
___NEED_GLO(___G_u_23_set_2d_symbol_2d_value_21_)
___NEED_GLO(___G_u_23_shift_2d_left)
___NEED_GLO(___G_u_23_shift_2d_right)
___NEED_GLO(___G_u_23_string_2d__3e_symbol)
___NEED_GLO(___G_u_23_string_2d_copy_21_)
___NEED_GLO(___G_u_23_string_2d_hash)
___NEED_GLO(___G_u_23_string_2d_length)
___NEED_GLO(___G_u_23_string_3d__3f_)
___NEED_GLO(___G_u_23_string_3f_)
___NEED_GLO(___G_u_23_symbol_2d_bound_3f_)
___NEED_GLO(___G_u_23_symbol_2d_hash)
___NEED_GLO(___G_u_23_symbol_2d_name)
___NEED_GLO(___G_u_23_symbol_2d_value)
___NEED_GLO(___G_u_23_symbol_3f_)
___NEED_GLO(___G_u_23_vector)
___NEED_GLO(___G_u_23_vector_2d_length)
___NEED_GLO(___G_u_23_vector_2d_ref)
___NEED_GLO(___G_u_23_vector_2d_set_21_)
___NEED_GLO(___G_u_23_vector_3f_)
___NEED_GLO(___G_u_23_void)
___NEED_GLO(___G_u_23_wrap_2a_)
___NEED_GLO(___G_u_23_wrap_2b_)
___NEED_GLO(___G_u_23_wrap_2d_)
___NEED_GLO(___G_unbound_2d_global_2d_exception_2d_variable)
___NEED_GLO(___G_unbound_2d_global_2d_exception_3f_)
___NEED_GLO(___G_user_2d_var)
___NEED_GLO(___G_vector)
___NEED_GLO(___G_vector_2d_length)
___NEED_GLO(___G_vector_2d_ref)
___NEED_GLO(___G_vector_2d_set_21_)
___NEED_GLO(___G_vector_3f_)
___NEED_GLO(___G_void)
___NEED_GLO(___G_with_2d_exception_2d_catcher)
___NEED_GLO(___G_with_2d_exception_2d_handler)
___NEED_GLO(___G_with_2d_traps)
___NEED_GLO(___G_write_2d_subu8vector)
___NEED_GLO(___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments)
___NEED_GLO(___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure)
___NEED_GLO(___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_)

___BEGIN_SYM
___DEF_SYM(0,___S__25_read,"%read")
___DEF_SYM(1,___S__25_trap,"%trap")
___DEF_SYM(2,___S__25_write,"%write")
___DEF_SYM(3,___S__2a_,"*")
___DEF_SYM(4,___S__2b_,"+")
___DEF_SYM(5,___S__2d_,"-")
___DEF_SYM(6,___S__2d__3e_fl,"->fl")
___DEF_SYM(7,___S__2f_,"/")
___DEF_SYM(8,___S__3c_,"<")
___DEF_SYM(9,___S__3c__3d_,"<=")
___DEF_SYM(10,___S__3d_,"=")
___DEF_SYM(11,___S__3e_,">")
___DEF_SYM(12,___S__3e__3d_,">=")
___DEF_SYM(13,___S_absent,"absent")
___DEF_SYM(14,___S_apply,"apply")
___DEF_SYM(15,___S_arity,"arity")
___DEF_SYM(16,___S_bitwise_2d_and,"bitwise-and")
___DEF_SYM(17,___S_bitwise_2d_or,"bitwise-or")
___DEF_SYM(18,___S_bitwise_2d_xor,"bitwise-xor")
___DEF_SYM(19,___S_bound_3f_,"bound?")
___DEF_SYM(20,___S_byte_2d_ref,"byte-ref")
___DEF_SYM(21,___S_byte_2d_set_21_,"byte-set!")
___DEF_SYM(22,___S_call,"call")
___DEF_SYM(23,___S_fields,"fields")
___DEF_SYM(24,___S_fix_3f_,"fix?")
___DEF_SYM(25,___S_fixnum_2d__3e_flonum,"fixnum->flonum")
___DEF_SYM(26,___S_flfloor,"flfloor")
___DEF_SYM(27,___S_flonum_2d__3e_fixnum,"flonum->fixnum")
___DEF_SYM(28,___S_flonum_2d_high,"flonum-high")
___DEF_SYM(29,___S_flonum_2d_low,"flonum-low")
___DEF_SYM(30,___S_flsqrt,"flsqrt")
___DEF_SYM(31,___S_fxdiv,"fxdiv")
___DEF_SYM(32,___S_index_3f_,"index?")
___DEF_SYM(33,___S_make_2d_flonum,"make-flonum")
___DEF_SYM(34,___S_make_2d_rec,"make-rec")
___DEF_SYM(35,___S_make_2d_string,"make-string")
___DEF_SYM(36,___S_num_3f_,"num?")
___DEF_SYM(37,___S_op_2a_,"op*")
___DEF_SYM(38,___S_op_2b_,"op+")
___DEF_SYM(39,___S_op_2d_,"op-")
___DEF_SYM(40,___S_overflow,"overflow")
___DEF_SYM(41,___S_port,"port")
___DEF_SYM(42,___S_quotient,"quotient")
___DEF_SYM(43,___S_range_3f_,"range?")
___DEF_SYM(44,___S_rec,"rec")
___DEF_SYM(45,___S_rec_2d_copy,"rec-copy")
___DEF_SYM(46,___S_rec_2d_fields,"rec-fields")
___DEF_SYM(47,___S_rec_2d_fields_2d_set,"rec-fields-set")
___DEF_SYM(48,___S_rec_2d_fields_2d_set_21_,"rec-fields-set!")
___DEF_SYM(49,___S_rec_3f_,"rec?")
___DEF_SYM(50,___S_remainder,"remainder")
___DEF_SYM(51,___S_shift_2d_left,"shift-left")
___DEF_SYM(52,___S_shift_2d_right,"shift-right")
___DEF_SYM(53,___S_shim,"shim")
___DEF_SYM(54,___S_shim_23_,"shim#")
___DEF_SYM(55,___S_string_2d_copy_21_,"string-copy!")
___DEF_SYM(56,___S_string_2d_hash,"string-hash")
___DEF_SYM(57,___S_string_3d__3f_,"string=?")
___DEF_SYM(58,___S_symbol_2d_name,"symbol-name")
___DEF_SYM(59,___S_translate,"translate")
___DEF_SYM(60,___S_trap,"trap")
___DEF_SYM(61,___S_u_23__25_clock,"u#%clock")
___DEF_SYM(62,___S_u_23__25_close,"u#%close")
___DEF_SYM(63,___S_u_23__25_closure_2d_parts,"u#%closure-parts")
___DEF_SYM(64,___S_u_23__25_dynamic,"u#%dynamic")
___DEF_SYM(65,___S_u_23__25_exit,"u#%exit")
___DEF_SYM(66,___S_u_23__25_open,"u#%open")
___DEF_SYM(67,___S_u_23__25_read,"u#%read")
___DEF_SYM(68,___S_u_23__25_record,"u#%record")
___DEF_SYM(69,___S_u_23__25_record_2d_ref,"u#%record-ref")
___DEF_SYM(70,___S_u_23__25_record_2d_set_21_,"u#%record-set!")
___DEF_SYM(71,___S_u_23__25_record_3f_,"u#%record?")
___DEF_SYM(72,___S_u_23__25_set_2d_dynamic_21_,"u#%set-dynamic!")
___DEF_SYM(73,___S_u_23__25_thread,"u#%thread")
___DEF_SYM(74,___S_u_23__25_write,"u#%write")
___DEF_SYM(75,___S_u_23__2a_,"u#*")
___DEF_SYM(76,___S_u_23__2b_,"u#+")
___DEF_SYM(77,___S_u_23__2d_,"u#-")
___DEF_SYM(78,___S_u_23__2f_,"u#/")
___DEF_SYM(79,___S_u_23__3c_,"u#<")
___DEF_SYM(80,___S_u_23__3c__3d_,"u#<=")
___DEF_SYM(81,___S_u_23__3d_,"u#=")
___DEF_SYM(82,___S_u_23__3e_,"u#>")
___DEF_SYM(83,___S_u_23__3e__3d_,"u#>=")
___DEF_SYM(84,___S_u_23_apply,"u#apply")
___DEF_SYM(85,___S_u_23_bitwise_2d_and,"u#bitwise-and")
___DEF_SYM(86,___S_u_23_bitwise_2d_or,"u#bitwise-or")
___DEF_SYM(87,___S_u_23_bitwise_2d_xor,"u#bitwise-xor")
___DEF_SYM(88,___S_u_23_byte_2d_ref,"u#byte-ref")
___DEF_SYM(89,___S_u_23_byte_2d_set_21_,"u#byte-set!")
___DEF_SYM(90,___S_u_23_call_2f_cc,"u#call/cc")
___DEF_SYM(91,___S_u_23_eof_2d_object,"u#eof-object")
___DEF_SYM(92,___S_u_23_fixnum_2d__3e_flonum,"u#fixnum->flonum")
___DEF_SYM(93,___S_u_23_fixnum_3f_,"u#fixnum?")
___DEF_SYM(94,___S_u_23_flfloor,"u#flfloor")
___DEF_SYM(95,___S_u_23_flonum_2d__3e_fixnum,"u#flonum->fixnum")
___DEF_SYM(96,___S_u_23_flonum_2d_high,"u#flonum-high")
___DEF_SYM(97,___S_u_23_flonum_2d_low,"u#flonum-low")
___DEF_SYM(98,___S_u_23_flonum_3f_,"u#flonum?")
___DEF_SYM(99,___S_u_23_flsqrt,"u#flsqrt")
___DEF_SYM(100,___S_u_23_make_2d_flonum,"u#make-flonum")
___DEF_SYM(101,___S_u_23_make_2d_string,"u#make-string")
___DEF_SYM(102,___S_u_23_quotient,"u#quotient")
___DEF_SYM(103,___S_u_23_record_3f_,"u#record?")
___DEF_SYM(104,___S_u_23_remainder,"u#remainder")
___DEF_SYM(105,___S_u_23_set_2d_symbol_2d_value_21_,"u#set-symbol-value!")
___DEF_SYM(106,___S_u_23_shift_2d_left,"u#shift-left")
___DEF_SYM(107,___S_u_23_shift_2d_right,"u#shift-right")
___DEF_SYM(108,___S_u_23_string_2d_copy_21_,"u#string-copy!")
___DEF_SYM(109,___S_u_23_string_2d_hash,"u#string-hash")
___DEF_SYM(110,___S_u_23_string_3d__3f_,"u#string=?")
___DEF_SYM(111,___S_u_23_symbol_2d_bound_3f_,"u#symbol-bound?")
___DEF_SYM(112,___S_u_23_symbol_2d_hash,"u#symbol-hash")
___DEF_SYM(113,___S_u_23_symbol_2d_name,"u#symbol-name")
___DEF_SYM(114,___S_u_23_symbol_2d_value,"u#symbol-value")
___DEF_SYM(115,___S_u_23_wrap_2a_,"u#wrap*")
___DEF_SYM(116,___S_u_23_wrap_2b_,"u#wrap+")
___DEF_SYM(117,___S_u_23_wrap_2d_,"u#wrap-")
___DEF_SYM(118,___S_unbound,"unbound")
___DEF_SYM(119,___S_unknown,"unknown")
___DEF_SYM(120,___S_user_2d_var,"user-var")
___DEF_SYM(121,___S_with_2d_traps,"with-traps")
___DEF_SYM(122,___S_wrap_2a_,"wrap*")
___DEF_SYM(123,___S_wrap_2b_,"wrap+")
___DEF_SYM(124,___S_wrap_2d_,"wrap-")
___END_SYM

#define ___SYM__25_read ___SYM(0,___S__25_read)
#define ___SYM__25_trap ___SYM(1,___S__25_trap)
#define ___SYM__25_write ___SYM(2,___S__25_write)
#define ___SYM__2a_ ___SYM(3,___S__2a_)
#define ___SYM__2b_ ___SYM(4,___S__2b_)
#define ___SYM__2d_ ___SYM(5,___S__2d_)
#define ___SYM__2d__3e_fl ___SYM(6,___S__2d__3e_fl)
#define ___SYM__2f_ ___SYM(7,___S__2f_)
#define ___SYM__3c_ ___SYM(8,___S__3c_)
#define ___SYM__3c__3d_ ___SYM(9,___S__3c__3d_)
#define ___SYM__3d_ ___SYM(10,___S__3d_)
#define ___SYM__3e_ ___SYM(11,___S__3e_)
#define ___SYM__3e__3d_ ___SYM(12,___S__3e__3d_)
#define ___SYM_absent ___SYM(13,___S_absent)
#define ___SYM_apply ___SYM(14,___S_apply)
#define ___SYM_arity ___SYM(15,___S_arity)
#define ___SYM_bitwise_2d_and ___SYM(16,___S_bitwise_2d_and)
#define ___SYM_bitwise_2d_or ___SYM(17,___S_bitwise_2d_or)
#define ___SYM_bitwise_2d_xor ___SYM(18,___S_bitwise_2d_xor)
#define ___SYM_bound_3f_ ___SYM(19,___S_bound_3f_)
#define ___SYM_byte_2d_ref ___SYM(20,___S_byte_2d_ref)
#define ___SYM_byte_2d_set_21_ ___SYM(21,___S_byte_2d_set_21_)
#define ___SYM_call ___SYM(22,___S_call)
#define ___SYM_fields ___SYM(23,___S_fields)
#define ___SYM_fix_3f_ ___SYM(24,___S_fix_3f_)
#define ___SYM_fixnum_2d__3e_flonum ___SYM(25,___S_fixnum_2d__3e_flonum)
#define ___SYM_flfloor ___SYM(26,___S_flfloor)
#define ___SYM_flonum_2d__3e_fixnum ___SYM(27,___S_flonum_2d__3e_fixnum)
#define ___SYM_flonum_2d_high ___SYM(28,___S_flonum_2d_high)
#define ___SYM_flonum_2d_low ___SYM(29,___S_flonum_2d_low)
#define ___SYM_flsqrt ___SYM(30,___S_flsqrt)
#define ___SYM_fxdiv ___SYM(31,___S_fxdiv)
#define ___SYM_index_3f_ ___SYM(32,___S_index_3f_)
#define ___SYM_make_2d_flonum ___SYM(33,___S_make_2d_flonum)
#define ___SYM_make_2d_rec ___SYM(34,___S_make_2d_rec)
#define ___SYM_make_2d_string ___SYM(35,___S_make_2d_string)
#define ___SYM_num_3f_ ___SYM(36,___S_num_3f_)
#define ___SYM_op_2a_ ___SYM(37,___S_op_2a_)
#define ___SYM_op_2b_ ___SYM(38,___S_op_2b_)
#define ___SYM_op_2d_ ___SYM(39,___S_op_2d_)
#define ___SYM_overflow ___SYM(40,___S_overflow)
#define ___SYM_port ___SYM(41,___S_port)
#define ___SYM_quotient ___SYM(42,___S_quotient)
#define ___SYM_range_3f_ ___SYM(43,___S_range_3f_)
#define ___SYM_rec ___SYM(44,___S_rec)
#define ___SYM_rec_2d_copy ___SYM(45,___S_rec_2d_copy)
#define ___SYM_rec_2d_fields ___SYM(46,___S_rec_2d_fields)
#define ___SYM_rec_2d_fields_2d_set ___SYM(47,___S_rec_2d_fields_2d_set)
#define ___SYM_rec_2d_fields_2d_set_21_ ___SYM(48,___S_rec_2d_fields_2d_set_21_)
#define ___SYM_rec_3f_ ___SYM(49,___S_rec_3f_)
#define ___SYM_remainder ___SYM(50,___S_remainder)
#define ___SYM_shift_2d_left ___SYM(51,___S_shift_2d_left)
#define ___SYM_shift_2d_right ___SYM(52,___S_shift_2d_right)
#define ___SYM_shim ___SYM(53,___S_shim)
#define ___SYM_shim_23_ ___SYM(54,___S_shim_23_)
#define ___SYM_string_2d_copy_21_ ___SYM(55,___S_string_2d_copy_21_)
#define ___SYM_string_2d_hash ___SYM(56,___S_string_2d_hash)
#define ___SYM_string_3d__3f_ ___SYM(57,___S_string_3d__3f_)
#define ___SYM_symbol_2d_name ___SYM(58,___S_symbol_2d_name)
#define ___SYM_translate ___SYM(59,___S_translate)
#define ___SYM_trap ___SYM(60,___S_trap)
#define ___SYM_u_23__25_clock ___SYM(61,___S_u_23__25_clock)
#define ___SYM_u_23__25_close ___SYM(62,___S_u_23__25_close)
#define ___SYM_u_23__25_closure_2d_parts ___SYM(63,___S_u_23__25_closure_2d_parts)
#define ___SYM_u_23__25_dynamic ___SYM(64,___S_u_23__25_dynamic)
#define ___SYM_u_23__25_exit ___SYM(65,___S_u_23__25_exit)
#define ___SYM_u_23__25_open ___SYM(66,___S_u_23__25_open)
#define ___SYM_u_23__25_read ___SYM(67,___S_u_23__25_read)
#define ___SYM_u_23__25_record ___SYM(68,___S_u_23__25_record)
#define ___SYM_u_23__25_record_2d_ref ___SYM(69,___S_u_23__25_record_2d_ref)
#define ___SYM_u_23__25_record_2d_set_21_ ___SYM(70,___S_u_23__25_record_2d_set_21_)
#define ___SYM_u_23__25_record_3f_ ___SYM(71,___S_u_23__25_record_3f_)
#define ___SYM_u_23__25_set_2d_dynamic_21_ ___SYM(72,___S_u_23__25_set_2d_dynamic_21_)
#define ___SYM_u_23__25_thread ___SYM(73,___S_u_23__25_thread)
#define ___SYM_u_23__25_write ___SYM(74,___S_u_23__25_write)
#define ___SYM_u_23__2a_ ___SYM(75,___S_u_23__2a_)
#define ___SYM_u_23__2b_ ___SYM(76,___S_u_23__2b_)
#define ___SYM_u_23__2d_ ___SYM(77,___S_u_23__2d_)
#define ___SYM_u_23__2f_ ___SYM(78,___S_u_23__2f_)
#define ___SYM_u_23__3c_ ___SYM(79,___S_u_23__3c_)
#define ___SYM_u_23__3c__3d_ ___SYM(80,___S_u_23__3c__3d_)
#define ___SYM_u_23__3d_ ___SYM(81,___S_u_23__3d_)
#define ___SYM_u_23__3e_ ___SYM(82,___S_u_23__3e_)
#define ___SYM_u_23__3e__3d_ ___SYM(83,___S_u_23__3e__3d_)
#define ___SYM_u_23_apply ___SYM(84,___S_u_23_apply)
#define ___SYM_u_23_bitwise_2d_and ___SYM(85,___S_u_23_bitwise_2d_and)
#define ___SYM_u_23_bitwise_2d_or ___SYM(86,___S_u_23_bitwise_2d_or)
#define ___SYM_u_23_bitwise_2d_xor ___SYM(87,___S_u_23_bitwise_2d_xor)
#define ___SYM_u_23_byte_2d_ref ___SYM(88,___S_u_23_byte_2d_ref)
#define ___SYM_u_23_byte_2d_set_21_ ___SYM(89,___S_u_23_byte_2d_set_21_)
#define ___SYM_u_23_call_2f_cc ___SYM(90,___S_u_23_call_2f_cc)
#define ___SYM_u_23_eof_2d_object ___SYM(91,___S_u_23_eof_2d_object)
#define ___SYM_u_23_fixnum_2d__3e_flonum ___SYM(92,___S_u_23_fixnum_2d__3e_flonum)
#define ___SYM_u_23_fixnum_3f_ ___SYM(93,___S_u_23_fixnum_3f_)
#define ___SYM_u_23_flfloor ___SYM(94,___S_u_23_flfloor)
#define ___SYM_u_23_flonum_2d__3e_fixnum ___SYM(95,___S_u_23_flonum_2d__3e_fixnum)
#define ___SYM_u_23_flonum_2d_high ___SYM(96,___S_u_23_flonum_2d_high)
#define ___SYM_u_23_flonum_2d_low ___SYM(97,___S_u_23_flonum_2d_low)
#define ___SYM_u_23_flonum_3f_ ___SYM(98,___S_u_23_flonum_3f_)
#define ___SYM_u_23_flsqrt ___SYM(99,___S_u_23_flsqrt)
#define ___SYM_u_23_make_2d_flonum ___SYM(100,___S_u_23_make_2d_flonum)
#define ___SYM_u_23_make_2d_string ___SYM(101,___S_u_23_make_2d_string)
#define ___SYM_u_23_quotient ___SYM(102,___S_u_23_quotient)
#define ___SYM_u_23_record_3f_ ___SYM(103,___S_u_23_record_3f_)
#define ___SYM_u_23_remainder ___SYM(104,___S_u_23_remainder)
#define ___SYM_u_23_set_2d_symbol_2d_value_21_ ___SYM(105,___S_u_23_set_2d_symbol_2d_value_21_)
#define ___SYM_u_23_shift_2d_left ___SYM(106,___S_u_23_shift_2d_left)
#define ___SYM_u_23_shift_2d_right ___SYM(107,___S_u_23_shift_2d_right)
#define ___SYM_u_23_string_2d_copy_21_ ___SYM(108,___S_u_23_string_2d_copy_21_)
#define ___SYM_u_23_string_2d_hash ___SYM(109,___S_u_23_string_2d_hash)
#define ___SYM_u_23_string_3d__3f_ ___SYM(110,___S_u_23_string_3d__3f_)
#define ___SYM_u_23_symbol_2d_bound_3f_ ___SYM(111,___S_u_23_symbol_2d_bound_3f_)
#define ___SYM_u_23_symbol_2d_hash ___SYM(112,___S_u_23_symbol_2d_hash)
#define ___SYM_u_23_symbol_2d_name ___SYM(113,___S_u_23_symbol_2d_name)
#define ___SYM_u_23_symbol_2d_value ___SYM(114,___S_u_23_symbol_2d_value)
#define ___SYM_u_23_wrap_2a_ ___SYM(115,___S_u_23_wrap_2a_)
#define ___SYM_u_23_wrap_2b_ ___SYM(116,___S_u_23_wrap_2b_)
#define ___SYM_u_23_wrap_2d_ ___SYM(117,___S_u_23_wrap_2d_)
#define ___SYM_unbound ___SYM(118,___S_unbound)
#define ___SYM_unknown ___SYM(119,___S_unknown)
#define ___SYM_user_2d_var ___SYM(120,___S_user_2d_var)
#define ___SYM_with_2d_traps ___SYM(121,___S_with_2d_traps)
#define ___SYM_wrap_2a_ ___SYM(122,___S_wrap_2a_)
#define ___SYM_wrap_2b_ ___SYM(123,___S_wrap_2b_)
#define ___SYM_wrap_2d_ ___SYM(124,___S_wrap_2d_)

___BEGIN_KEY
___DEF_KEY(0,___K_path,"path")
___DEF_KEY(1,___K_permissions,"permissions")
___END_KEY

#define ___KEY_path ___KEY(0,___K_path)
#define ___KEY_permissions ___KEY(1,___K_permissions)

___BEGIN_GLO
___DEF_GLO(0,"##type-1-rec")
___DEF_GLO(1,"->fl")
___DEF_GLO(2,"absent")
___DEF_GLO(3,"bound?")
___DEF_GLO(4,"dynamic")
___DEF_GLO(5,"fix?")
___DEF_GLO(6,"fxdiv")
___DEF_GLO(7,"index?")
___DEF_GLO(8,"make-rec")
___DEF_GLO(9,"max-fix")
___DEF_GLO(10,"num?")
___DEF_GLO(11,"op*")
___DEF_GLO(12,"op+")
___DEF_GLO(13,"op-")
___DEF_GLO(14,"port")
___DEF_GLO(15,"ports")
___DEF_GLO(16,"range?")
___DEF_GLO(17,"rec-copy")
___DEF_GLO(18,"rec-fields")
___DEF_GLO(19,"rec-fields-set")
___DEF_GLO(20,"rec-fields-set!")
___DEF_GLO(21,"rec?")
___DEF_GLO(22,"shim#")
___DEF_GLO(23,"translate")
___DEF_GLO(24,"trap")
___DEF_GLO(25,"trap-var")
___DEF_GLO(26,"u#%clock")
___DEF_GLO(27,"u#%close")
___DEF_GLO(28,"u#%closure-parts")
___DEF_GLO(29,"u#%dynamic")
___DEF_GLO(30,"u#%exit")
___DEF_GLO(31,"u#%open")
___DEF_GLO(32,"u#%read")
___DEF_GLO(33,"u#%record")
___DEF_GLO(34,"u#%record-ref")
___DEF_GLO(35,"u#%record-set!")
___DEF_GLO(36,"u#%record?")
___DEF_GLO(37,"u#%set-dynamic!")
___DEF_GLO(38,"u#%thread")
___DEF_GLO(39,"u#%write")
___DEF_GLO(40,"u#*")
___DEF_GLO(41,"u#+")
___DEF_GLO(42,"u#-")
___DEF_GLO(43,"u#/")
___DEF_GLO(44,"u#<")
___DEF_GLO(45,"u#<=")
___DEF_GLO(46,"u#=")
___DEF_GLO(47,"u#>")
___DEF_GLO(48,"u#>=")
___DEF_GLO(49,"u#apply")
___DEF_GLO(50,"u#bitwise-and")
___DEF_GLO(51,"u#bitwise-or")
___DEF_GLO(52,"u#bitwise-xor")
___DEF_GLO(53,"u#byte-ref")
___DEF_GLO(54,"u#byte-set!")
___DEF_GLO(55,"u#call/cc")
___DEF_GLO(56,"u#car")
___DEF_GLO(57,"u#cdr")
___DEF_GLO(58,"u#char->integer")
___DEF_GLO(59,"u#char?")
___DEF_GLO(60,"u#cons")
___DEF_GLO(61,"u#eof-object")
___DEF_GLO(62,"u#eq?")
___DEF_GLO(63,"u#fixnum->flonum")
___DEF_GLO(64,"u#fixnum?")
___DEF_GLO(65,"u#flfloor")
___DEF_GLO(66,"u#flonum->fixnum")
___DEF_GLO(67,"u#flonum-high")
___DEF_GLO(68,"u#flonum-low")
___DEF_GLO(69,"u#flonum?")
___DEF_GLO(70,"u#flsqrt")
___DEF_GLO(71,"u#integer->char")
___DEF_GLO(72,"u#make-flonum")
___DEF_GLO(73,"u#make-string")
___DEF_GLO(74,"u#make-symbol")
___DEF_GLO(75,"u#make-vector")
___DEF_GLO(76,"u#null?")
___DEF_GLO(77,"u#pair?")
___DEF_GLO(78,"u#procedure?")
___DEF_GLO(79,"u#quotient")
___DEF_GLO(80,"u#record?")
___DEF_GLO(81,"u#remainder")
___DEF_GLO(82,"u#set-car!")
___DEF_GLO(83,"u#set-cdr!")
___DEF_GLO(84,"u#set-symbol-value!")
___DEF_GLO(85,"u#shift-left")
___DEF_GLO(86,"u#shift-right")
___DEF_GLO(87,"u#string->symbol")
___DEF_GLO(88,"u#string-copy!")
___DEF_GLO(89,"u#string-hash")
___DEF_GLO(90,"u#string-length")
___DEF_GLO(91,"u#string=?")
___DEF_GLO(92,"u#string?")
___DEF_GLO(93,"u#symbol-bound?")
___DEF_GLO(94,"u#symbol-hash")
___DEF_GLO(95,"u#symbol-name")
___DEF_GLO(96,"u#symbol-value")
___DEF_GLO(97,"u#symbol?")
___DEF_GLO(98,"u#vector")
___DEF_GLO(99,"u#vector-length")
___DEF_GLO(100,"u#vector-ref")
___DEF_GLO(101,"u#vector-set!")
___DEF_GLO(102,"u#vector?")
___DEF_GLO(103,"u#void")
___DEF_GLO(104,"u#wrap*")
___DEF_GLO(105,"u#wrap+")
___DEF_GLO(106,"u#wrap-")
___DEF_GLO(107,"user-var")
___DEF_GLO(108,"with-traps")
___DEF_GLO(109,"##append")
___DEF_GLO(110,"##apply")
___DEF_GLO(111,"##call-with-current-continuation")
___DEF_GLO(112,"##direct-structure-set")
___DEF_GLO(113,"##exit")
___DEF_GLO(114,"##force-output")
___DEF_GLO(115,"##length")
___DEF_GLO(116,"##list->vector")
___DEF_GLO(117,"##list?")
___DEF_GLO(118,"##make-global-var")
___DEF_GLO(119,"##make-string")
___DEF_GLO(120,"##make-u8vector")
___DEF_GLO(121,"##max-fixnum")
___DEF_GLO(122,"##newline1")
___DEF_GLO(123,"##procedure-name")
___DEF_GLO(124,"##stderr-port")
___DEF_GLO(125,"##stdin-port")
___DEF_GLO(126,"##stdout-port")
___DEF_GLO(127,"##string->symbol")
___DEF_GLO(128,"##string->uninterned-symbol")
___DEF_GLO(129,"##string-append")
___DEF_GLO(130,"##string=?")
___DEF_GLO(131,"##structure-copy")
___DEF_GLO(132,"##substring")
___DEF_GLO(133,"##substring-move!")
___DEF_GLO(134,"##symbol->string")
___DEF_GLO(135,"##type-type")
___DEF_GLO(136,"##vector->list")
___DEF_GLO(137,"##write")
___DEF_GLO(138,"car")
___DEF_GLO(139,"cdr")
___DEF_GLO(140,"char->integer")
___DEF_GLO(141,"char?")
___DEF_GLO(142,"close-port")
___DEF_GLO(143,"cons")
___DEF_GLO(144,"current-time")
___DEF_GLO(145,"display-exception")
___DEF_GLO(146,"divide-by-zero-exception-arguments")

___DEF_GLO(147,"divide-by-zero-exception-procedure")

___DEF_GLO(148,"divide-by-zero-exception?")
___DEF_GLO(149,"eq?")
___DEF_GLO(150,"error")
___DEF_GLO(151,"force-output")
___DEF_GLO(152,"integer->char")
___DEF_GLO(153,"make-vector")
___DEF_GLO(154,"nonprocedure-operator-exception-arguments")

___DEF_GLO(155,"nonprocedure-operator-exception-operator")

___DEF_GLO(156,"nonprocedure-operator-exception?")
___DEF_GLO(157,"null?")
___DEF_GLO(158,"open-input-file")
___DEF_GLO(159,"open-output-file")
___DEF_GLO(160,"pair?")
___DEF_GLO(161,"procedure?")
___DEF_GLO(162,"range-exception-arguments")
___DEF_GLO(163,"range-exception-procedure")
___DEF_GLO(164,"range-exception?")
___DEF_GLO(165,"read-subu8vector")
___DEF_GLO(166,"set-car!")
___DEF_GLO(167,"set-cdr!")
___DEF_GLO(168,"string->symbol")
___DEF_GLO(169,"string->uninterned-symbol")
___DEF_GLO(170,"string-length")
___DEF_GLO(171,"string?")
___DEF_GLO(172,"symbol?")
___DEF_GLO(173,"time->seconds")
___DEF_GLO(174,"type-exception-arguments")
___DEF_GLO(175,"type-exception-procedure")
___DEF_GLO(176,"type-exception?")
___DEF_GLO(177,"unbound-global-exception-variable")

___DEF_GLO(178,"unbound-global-exception?")
___DEF_GLO(179,"vector")
___DEF_GLO(180,"vector-length")
___DEF_GLO(181,"vector-ref")
___DEF_GLO(182,"vector-set!")
___DEF_GLO(183,"vector?")
___DEF_GLO(184,"void")
___DEF_GLO(185,"with-exception-catcher")
___DEF_GLO(186,"with-exception-handler")
___DEF_GLO(187,"write-subu8vector")
___DEF_GLO(188,"wrong-number-of-arguments-exception-arguments")

___DEF_GLO(189,"wrong-number-of-arguments-exception-procedure")

___DEF_GLO(190,"wrong-number-of-arguments-exception?")

___END_GLO

#define ___GLO__23__23_type_2d_1_2d_rec ___GLO(0,___G__23__23_type_2d_1_2d_rec)
#define ___PRM__23__23_type_2d_1_2d_rec ___PRM(0,___G__23__23_type_2d_1_2d_rec)
#define ___GLO__2d__3e_fl ___GLO(1,___G__2d__3e_fl)
#define ___PRM__2d__3e_fl ___PRM(1,___G__2d__3e_fl)
#define ___GLO_absent ___GLO(2,___G_absent)
#define ___PRM_absent ___PRM(2,___G_absent)
#define ___GLO_bound_3f_ ___GLO(3,___G_bound_3f_)
#define ___PRM_bound_3f_ ___PRM(3,___G_bound_3f_)
#define ___GLO_dynamic ___GLO(4,___G_dynamic)
#define ___PRM_dynamic ___PRM(4,___G_dynamic)
#define ___GLO_fix_3f_ ___GLO(5,___G_fix_3f_)
#define ___PRM_fix_3f_ ___PRM(5,___G_fix_3f_)
#define ___GLO_fxdiv ___GLO(6,___G_fxdiv)
#define ___PRM_fxdiv ___PRM(6,___G_fxdiv)
#define ___GLO_index_3f_ ___GLO(7,___G_index_3f_)
#define ___PRM_index_3f_ ___PRM(7,___G_index_3f_)
#define ___GLO_make_2d_rec ___GLO(8,___G_make_2d_rec)
#define ___PRM_make_2d_rec ___PRM(8,___G_make_2d_rec)
#define ___GLO_max_2d_fix ___GLO(9,___G_max_2d_fix)
#define ___PRM_max_2d_fix ___PRM(9,___G_max_2d_fix)
#define ___GLO_num_3f_ ___GLO(10,___G_num_3f_)
#define ___PRM_num_3f_ ___PRM(10,___G_num_3f_)
#define ___GLO_op_2a_ ___GLO(11,___G_op_2a_)
#define ___PRM_op_2a_ ___PRM(11,___G_op_2a_)
#define ___GLO_op_2b_ ___GLO(12,___G_op_2b_)
#define ___PRM_op_2b_ ___PRM(12,___G_op_2b_)
#define ___GLO_op_2d_ ___GLO(13,___G_op_2d_)
#define ___PRM_op_2d_ ___PRM(13,___G_op_2d_)
#define ___GLO_port ___GLO(14,___G_port)
#define ___PRM_port ___PRM(14,___G_port)
#define ___GLO_ports ___GLO(15,___G_ports)
#define ___PRM_ports ___PRM(15,___G_ports)
#define ___GLO_range_3f_ ___GLO(16,___G_range_3f_)
#define ___PRM_range_3f_ ___PRM(16,___G_range_3f_)
#define ___GLO_rec_2d_copy ___GLO(17,___G_rec_2d_copy)
#define ___PRM_rec_2d_copy ___PRM(17,___G_rec_2d_copy)
#define ___GLO_rec_2d_fields ___GLO(18,___G_rec_2d_fields)
#define ___PRM_rec_2d_fields ___PRM(18,___G_rec_2d_fields)
#define ___GLO_rec_2d_fields_2d_set ___GLO(19,___G_rec_2d_fields_2d_set)
#define ___PRM_rec_2d_fields_2d_set ___PRM(19,___G_rec_2d_fields_2d_set)
#define ___GLO_rec_2d_fields_2d_set_21_ ___GLO(20,___G_rec_2d_fields_2d_set_21_)
#define ___PRM_rec_2d_fields_2d_set_21_ ___PRM(20,___G_rec_2d_fields_2d_set_21_)
#define ___GLO_rec_3f_ ___GLO(21,___G_rec_3f_)
#define ___PRM_rec_3f_ ___PRM(21,___G_rec_3f_)
#define ___GLO_shim_23_ ___GLO(22,___G_shim_23_)
#define ___PRM_shim_23_ ___PRM(22,___G_shim_23_)
#define ___GLO_translate ___GLO(23,___G_translate)
#define ___PRM_translate ___PRM(23,___G_translate)
#define ___GLO_trap ___GLO(24,___G_trap)
#define ___PRM_trap ___PRM(24,___G_trap)
#define ___GLO_trap_2d_var ___GLO(25,___G_trap_2d_var)
#define ___PRM_trap_2d_var ___PRM(25,___G_trap_2d_var)
#define ___GLO_u_23__25_clock ___GLO(26,___G_u_23__25_clock)
#define ___PRM_u_23__25_clock ___PRM(26,___G_u_23__25_clock)
#define ___GLO_u_23__25_close ___GLO(27,___G_u_23__25_close)
#define ___PRM_u_23__25_close ___PRM(27,___G_u_23__25_close)
#define ___GLO_u_23__25_closure_2d_parts ___GLO(28,___G_u_23__25_closure_2d_parts)
#define ___PRM_u_23__25_closure_2d_parts ___PRM(28,___G_u_23__25_closure_2d_parts)
#define ___GLO_u_23__25_dynamic ___GLO(29,___G_u_23__25_dynamic)
#define ___PRM_u_23__25_dynamic ___PRM(29,___G_u_23__25_dynamic)
#define ___GLO_u_23__25_exit ___GLO(30,___G_u_23__25_exit)
#define ___PRM_u_23__25_exit ___PRM(30,___G_u_23__25_exit)
#define ___GLO_u_23__25_open ___GLO(31,___G_u_23__25_open)
#define ___PRM_u_23__25_open ___PRM(31,___G_u_23__25_open)
#define ___GLO_u_23__25_read ___GLO(32,___G_u_23__25_read)
#define ___PRM_u_23__25_read ___PRM(32,___G_u_23__25_read)
#define ___GLO_u_23__25_record ___GLO(33,___G_u_23__25_record)
#define ___PRM_u_23__25_record ___PRM(33,___G_u_23__25_record)
#define ___GLO_u_23__25_record_2d_ref ___GLO(34,___G_u_23__25_record_2d_ref)
#define ___PRM_u_23__25_record_2d_ref ___PRM(34,___G_u_23__25_record_2d_ref)
#define ___GLO_u_23__25_record_2d_set_21_ ___GLO(35,___G_u_23__25_record_2d_set_21_)
#define ___PRM_u_23__25_record_2d_set_21_ ___PRM(35,___G_u_23__25_record_2d_set_21_)
#define ___GLO_u_23__25_record_3f_ ___GLO(36,___G_u_23__25_record_3f_)
#define ___PRM_u_23__25_record_3f_ ___PRM(36,___G_u_23__25_record_3f_)
#define ___GLO_u_23__25_set_2d_dynamic_21_ ___GLO(37,___G_u_23__25_set_2d_dynamic_21_)
#define ___PRM_u_23__25_set_2d_dynamic_21_ ___PRM(37,___G_u_23__25_set_2d_dynamic_21_)
#define ___GLO_u_23__25_thread ___GLO(38,___G_u_23__25_thread)
#define ___PRM_u_23__25_thread ___PRM(38,___G_u_23__25_thread)
#define ___GLO_u_23__25_write ___GLO(39,___G_u_23__25_write)
#define ___PRM_u_23__25_write ___PRM(39,___G_u_23__25_write)
#define ___GLO_u_23__2a_ ___GLO(40,___G_u_23__2a_)
#define ___PRM_u_23__2a_ ___PRM(40,___G_u_23__2a_)
#define ___GLO_u_23__2b_ ___GLO(41,___G_u_23__2b_)
#define ___PRM_u_23__2b_ ___PRM(41,___G_u_23__2b_)
#define ___GLO_u_23__2d_ ___GLO(42,___G_u_23__2d_)
#define ___PRM_u_23__2d_ ___PRM(42,___G_u_23__2d_)
#define ___GLO_u_23__2f_ ___GLO(43,___G_u_23__2f_)
#define ___PRM_u_23__2f_ ___PRM(43,___G_u_23__2f_)
#define ___GLO_u_23__3c_ ___GLO(44,___G_u_23__3c_)
#define ___PRM_u_23__3c_ ___PRM(44,___G_u_23__3c_)
#define ___GLO_u_23__3c__3d_ ___GLO(45,___G_u_23__3c__3d_)
#define ___PRM_u_23__3c__3d_ ___PRM(45,___G_u_23__3c__3d_)
#define ___GLO_u_23__3d_ ___GLO(46,___G_u_23__3d_)
#define ___PRM_u_23__3d_ ___PRM(46,___G_u_23__3d_)
#define ___GLO_u_23__3e_ ___GLO(47,___G_u_23__3e_)
#define ___PRM_u_23__3e_ ___PRM(47,___G_u_23__3e_)
#define ___GLO_u_23__3e__3d_ ___GLO(48,___G_u_23__3e__3d_)
#define ___PRM_u_23__3e__3d_ ___PRM(48,___G_u_23__3e__3d_)
#define ___GLO_u_23_apply ___GLO(49,___G_u_23_apply)
#define ___PRM_u_23_apply ___PRM(49,___G_u_23_apply)
#define ___GLO_u_23_bitwise_2d_and ___GLO(50,___G_u_23_bitwise_2d_and)
#define ___PRM_u_23_bitwise_2d_and ___PRM(50,___G_u_23_bitwise_2d_and)
#define ___GLO_u_23_bitwise_2d_or ___GLO(51,___G_u_23_bitwise_2d_or)
#define ___PRM_u_23_bitwise_2d_or ___PRM(51,___G_u_23_bitwise_2d_or)
#define ___GLO_u_23_bitwise_2d_xor ___GLO(52,___G_u_23_bitwise_2d_xor)
#define ___PRM_u_23_bitwise_2d_xor ___PRM(52,___G_u_23_bitwise_2d_xor)
#define ___GLO_u_23_byte_2d_ref ___GLO(53,___G_u_23_byte_2d_ref)
#define ___PRM_u_23_byte_2d_ref ___PRM(53,___G_u_23_byte_2d_ref)
#define ___GLO_u_23_byte_2d_set_21_ ___GLO(54,___G_u_23_byte_2d_set_21_)
#define ___PRM_u_23_byte_2d_set_21_ ___PRM(54,___G_u_23_byte_2d_set_21_)
#define ___GLO_u_23_call_2f_cc ___GLO(55,___G_u_23_call_2f_cc)
#define ___PRM_u_23_call_2f_cc ___PRM(55,___G_u_23_call_2f_cc)
#define ___GLO_u_23_car ___GLO(56,___G_u_23_car)
#define ___PRM_u_23_car ___PRM(56,___G_u_23_car)
#define ___GLO_u_23_cdr ___GLO(57,___G_u_23_cdr)
#define ___PRM_u_23_cdr ___PRM(57,___G_u_23_cdr)
#define ___GLO_u_23_char_2d__3e_integer ___GLO(58,___G_u_23_char_2d__3e_integer)
#define ___PRM_u_23_char_2d__3e_integer ___PRM(58,___G_u_23_char_2d__3e_integer)
#define ___GLO_u_23_char_3f_ ___GLO(59,___G_u_23_char_3f_)
#define ___PRM_u_23_char_3f_ ___PRM(59,___G_u_23_char_3f_)
#define ___GLO_u_23_cons ___GLO(60,___G_u_23_cons)
#define ___PRM_u_23_cons ___PRM(60,___G_u_23_cons)
#define ___GLO_u_23_eof_2d_object ___GLO(61,___G_u_23_eof_2d_object)
#define ___PRM_u_23_eof_2d_object ___PRM(61,___G_u_23_eof_2d_object)
#define ___GLO_u_23_eq_3f_ ___GLO(62,___G_u_23_eq_3f_)
#define ___PRM_u_23_eq_3f_ ___PRM(62,___G_u_23_eq_3f_)
#define ___GLO_u_23_fixnum_2d__3e_flonum ___GLO(63,___G_u_23_fixnum_2d__3e_flonum)
#define ___PRM_u_23_fixnum_2d__3e_flonum ___PRM(63,___G_u_23_fixnum_2d__3e_flonum)
#define ___GLO_u_23_fixnum_3f_ ___GLO(64,___G_u_23_fixnum_3f_)
#define ___PRM_u_23_fixnum_3f_ ___PRM(64,___G_u_23_fixnum_3f_)
#define ___GLO_u_23_flfloor ___GLO(65,___G_u_23_flfloor)
#define ___PRM_u_23_flfloor ___PRM(65,___G_u_23_flfloor)
#define ___GLO_u_23_flonum_2d__3e_fixnum ___GLO(66,___G_u_23_flonum_2d__3e_fixnum)
#define ___PRM_u_23_flonum_2d__3e_fixnum ___PRM(66,___G_u_23_flonum_2d__3e_fixnum)
#define ___GLO_u_23_flonum_2d_high ___GLO(67,___G_u_23_flonum_2d_high)
#define ___PRM_u_23_flonum_2d_high ___PRM(67,___G_u_23_flonum_2d_high)
#define ___GLO_u_23_flonum_2d_low ___GLO(68,___G_u_23_flonum_2d_low)
#define ___PRM_u_23_flonum_2d_low ___PRM(68,___G_u_23_flonum_2d_low)
#define ___GLO_u_23_flonum_3f_ ___GLO(69,___G_u_23_flonum_3f_)
#define ___PRM_u_23_flonum_3f_ ___PRM(69,___G_u_23_flonum_3f_)
#define ___GLO_u_23_flsqrt ___GLO(70,___G_u_23_flsqrt)
#define ___PRM_u_23_flsqrt ___PRM(70,___G_u_23_flsqrt)
#define ___GLO_u_23_integer_2d__3e_char ___GLO(71,___G_u_23_integer_2d__3e_char)
#define ___PRM_u_23_integer_2d__3e_char ___PRM(71,___G_u_23_integer_2d__3e_char)
#define ___GLO_u_23_make_2d_flonum ___GLO(72,___G_u_23_make_2d_flonum)
#define ___PRM_u_23_make_2d_flonum ___PRM(72,___G_u_23_make_2d_flonum)
#define ___GLO_u_23_make_2d_string ___GLO(73,___G_u_23_make_2d_string)
#define ___PRM_u_23_make_2d_string ___PRM(73,___G_u_23_make_2d_string)
#define ___GLO_u_23_make_2d_symbol ___GLO(74,___G_u_23_make_2d_symbol)
#define ___PRM_u_23_make_2d_symbol ___PRM(74,___G_u_23_make_2d_symbol)
#define ___GLO_u_23_make_2d_vector ___GLO(75,___G_u_23_make_2d_vector)
#define ___PRM_u_23_make_2d_vector ___PRM(75,___G_u_23_make_2d_vector)
#define ___GLO_u_23_null_3f_ ___GLO(76,___G_u_23_null_3f_)
#define ___PRM_u_23_null_3f_ ___PRM(76,___G_u_23_null_3f_)
#define ___GLO_u_23_pair_3f_ ___GLO(77,___G_u_23_pair_3f_)
#define ___PRM_u_23_pair_3f_ ___PRM(77,___G_u_23_pair_3f_)
#define ___GLO_u_23_procedure_3f_ ___GLO(78,___G_u_23_procedure_3f_)
#define ___PRM_u_23_procedure_3f_ ___PRM(78,___G_u_23_procedure_3f_)
#define ___GLO_u_23_quotient ___GLO(79,___G_u_23_quotient)
#define ___PRM_u_23_quotient ___PRM(79,___G_u_23_quotient)
#define ___GLO_u_23_record_3f_ ___GLO(80,___G_u_23_record_3f_)
#define ___PRM_u_23_record_3f_ ___PRM(80,___G_u_23_record_3f_)
#define ___GLO_u_23_remainder ___GLO(81,___G_u_23_remainder)
#define ___PRM_u_23_remainder ___PRM(81,___G_u_23_remainder)
#define ___GLO_u_23_set_2d_car_21_ ___GLO(82,___G_u_23_set_2d_car_21_)
#define ___PRM_u_23_set_2d_car_21_ ___PRM(82,___G_u_23_set_2d_car_21_)
#define ___GLO_u_23_set_2d_cdr_21_ ___GLO(83,___G_u_23_set_2d_cdr_21_)
#define ___PRM_u_23_set_2d_cdr_21_ ___PRM(83,___G_u_23_set_2d_cdr_21_)
#define ___GLO_u_23_set_2d_symbol_2d_value_21_ ___GLO(84,___G_u_23_set_2d_symbol_2d_value_21_)
#define ___PRM_u_23_set_2d_symbol_2d_value_21_ ___PRM(84,___G_u_23_set_2d_symbol_2d_value_21_)
#define ___GLO_u_23_shift_2d_left ___GLO(85,___G_u_23_shift_2d_left)
#define ___PRM_u_23_shift_2d_left ___PRM(85,___G_u_23_shift_2d_left)
#define ___GLO_u_23_shift_2d_right ___GLO(86,___G_u_23_shift_2d_right)
#define ___PRM_u_23_shift_2d_right ___PRM(86,___G_u_23_shift_2d_right)
#define ___GLO_u_23_string_2d__3e_symbol ___GLO(87,___G_u_23_string_2d__3e_symbol)
#define ___PRM_u_23_string_2d__3e_symbol ___PRM(87,___G_u_23_string_2d__3e_symbol)
#define ___GLO_u_23_string_2d_copy_21_ ___GLO(88,___G_u_23_string_2d_copy_21_)
#define ___PRM_u_23_string_2d_copy_21_ ___PRM(88,___G_u_23_string_2d_copy_21_)
#define ___GLO_u_23_string_2d_hash ___GLO(89,___G_u_23_string_2d_hash)
#define ___PRM_u_23_string_2d_hash ___PRM(89,___G_u_23_string_2d_hash)
#define ___GLO_u_23_string_2d_length ___GLO(90,___G_u_23_string_2d_length)
#define ___PRM_u_23_string_2d_length ___PRM(90,___G_u_23_string_2d_length)
#define ___GLO_u_23_string_3d__3f_ ___GLO(91,___G_u_23_string_3d__3f_)
#define ___PRM_u_23_string_3d__3f_ ___PRM(91,___G_u_23_string_3d__3f_)
#define ___GLO_u_23_string_3f_ ___GLO(92,___G_u_23_string_3f_)
#define ___PRM_u_23_string_3f_ ___PRM(92,___G_u_23_string_3f_)
#define ___GLO_u_23_symbol_2d_bound_3f_ ___GLO(93,___G_u_23_symbol_2d_bound_3f_)
#define ___PRM_u_23_symbol_2d_bound_3f_ ___PRM(93,___G_u_23_symbol_2d_bound_3f_)
#define ___GLO_u_23_symbol_2d_hash ___GLO(94,___G_u_23_symbol_2d_hash)
#define ___PRM_u_23_symbol_2d_hash ___PRM(94,___G_u_23_symbol_2d_hash)
#define ___GLO_u_23_symbol_2d_name ___GLO(95,___G_u_23_symbol_2d_name)
#define ___PRM_u_23_symbol_2d_name ___PRM(95,___G_u_23_symbol_2d_name)
#define ___GLO_u_23_symbol_2d_value ___GLO(96,___G_u_23_symbol_2d_value)
#define ___PRM_u_23_symbol_2d_value ___PRM(96,___G_u_23_symbol_2d_value)
#define ___GLO_u_23_symbol_3f_ ___GLO(97,___G_u_23_symbol_3f_)
#define ___PRM_u_23_symbol_3f_ ___PRM(97,___G_u_23_symbol_3f_)
#define ___GLO_u_23_vector ___GLO(98,___G_u_23_vector)
#define ___PRM_u_23_vector ___PRM(98,___G_u_23_vector)
#define ___GLO_u_23_vector_2d_length ___GLO(99,___G_u_23_vector_2d_length)
#define ___PRM_u_23_vector_2d_length ___PRM(99,___G_u_23_vector_2d_length)
#define ___GLO_u_23_vector_2d_ref ___GLO(100,___G_u_23_vector_2d_ref)
#define ___PRM_u_23_vector_2d_ref ___PRM(100,___G_u_23_vector_2d_ref)
#define ___GLO_u_23_vector_2d_set_21_ ___GLO(101,___G_u_23_vector_2d_set_21_)
#define ___PRM_u_23_vector_2d_set_21_ ___PRM(101,___G_u_23_vector_2d_set_21_)
#define ___GLO_u_23_vector_3f_ ___GLO(102,___G_u_23_vector_3f_)
#define ___PRM_u_23_vector_3f_ ___PRM(102,___G_u_23_vector_3f_)
#define ___GLO_u_23_void ___GLO(103,___G_u_23_void)
#define ___PRM_u_23_void ___PRM(103,___G_u_23_void)
#define ___GLO_u_23_wrap_2a_ ___GLO(104,___G_u_23_wrap_2a_)
#define ___PRM_u_23_wrap_2a_ ___PRM(104,___G_u_23_wrap_2a_)
#define ___GLO_u_23_wrap_2b_ ___GLO(105,___G_u_23_wrap_2b_)
#define ___PRM_u_23_wrap_2b_ ___PRM(105,___G_u_23_wrap_2b_)
#define ___GLO_u_23_wrap_2d_ ___GLO(106,___G_u_23_wrap_2d_)
#define ___PRM_u_23_wrap_2d_ ___PRM(106,___G_u_23_wrap_2d_)
#define ___GLO_user_2d_var ___GLO(107,___G_user_2d_var)
#define ___PRM_user_2d_var ___PRM(107,___G_user_2d_var)
#define ___GLO_with_2d_traps ___GLO(108,___G_with_2d_traps)
#define ___PRM_with_2d_traps ___PRM(108,___G_with_2d_traps)
#define ___GLO__23__23_append ___GLO(109,___G__23__23_append)
#define ___PRM__23__23_append ___PRM(109,___G__23__23_append)
#define ___GLO__23__23_apply ___GLO(110,___G__23__23_apply)
#define ___PRM__23__23_apply ___PRM(110,___G__23__23_apply)
#define ___GLO__23__23_call_2d_with_2d_current_2d_continuation ___GLO(111,___G__23__23_call_2d_with_2d_current_2d_continuation)
#define ___PRM__23__23_call_2d_with_2d_current_2d_continuation ___PRM(111,___G__23__23_call_2d_with_2d_current_2d_continuation)
#define ___GLO__23__23_direct_2d_structure_2d_set ___GLO(112,___G__23__23_direct_2d_structure_2d_set)
#define ___PRM__23__23_direct_2d_structure_2d_set ___PRM(112,___G__23__23_direct_2d_structure_2d_set)
#define ___GLO__23__23_exit ___GLO(113,___G__23__23_exit)
#define ___PRM__23__23_exit ___PRM(113,___G__23__23_exit)
#define ___GLO__23__23_force_2d_output ___GLO(114,___G__23__23_force_2d_output)
#define ___PRM__23__23_force_2d_output ___PRM(114,___G__23__23_force_2d_output)
#define ___GLO__23__23_length ___GLO(115,___G__23__23_length)
#define ___PRM__23__23_length ___PRM(115,___G__23__23_length)
#define ___GLO__23__23_list_2d__3e_vector ___GLO(116,___G__23__23_list_2d__3e_vector)
#define ___PRM__23__23_list_2d__3e_vector ___PRM(116,___G__23__23_list_2d__3e_vector)
#define ___GLO__23__23_list_3f_ ___GLO(117,___G__23__23_list_3f_)
#define ___PRM__23__23_list_3f_ ___PRM(117,___G__23__23_list_3f_)
#define ___GLO__23__23_make_2d_global_2d_var ___GLO(118,___G__23__23_make_2d_global_2d_var)
#define ___PRM__23__23_make_2d_global_2d_var ___PRM(118,___G__23__23_make_2d_global_2d_var)
#define ___GLO__23__23_make_2d_string ___GLO(119,___G__23__23_make_2d_string)
#define ___PRM__23__23_make_2d_string ___PRM(119,___G__23__23_make_2d_string)
#define ___GLO__23__23_make_2d_u8vector ___GLO(120,___G__23__23_make_2d_u8vector)
#define ___PRM__23__23_make_2d_u8vector ___PRM(120,___G__23__23_make_2d_u8vector)
#define ___GLO__23__23_max_2d_fixnum ___GLO(121,___G__23__23_max_2d_fixnum)
#define ___PRM__23__23_max_2d_fixnum ___PRM(121,___G__23__23_max_2d_fixnum)
#define ___GLO__23__23_newline1 ___GLO(122,___G__23__23_newline1)
#define ___PRM__23__23_newline1 ___PRM(122,___G__23__23_newline1)
#define ___GLO__23__23_procedure_2d_name ___GLO(123,___G__23__23_procedure_2d_name)
#define ___PRM__23__23_procedure_2d_name ___PRM(123,___G__23__23_procedure_2d_name)
#define ___GLO__23__23_stderr_2d_port ___GLO(124,___G__23__23_stderr_2d_port)
#define ___PRM__23__23_stderr_2d_port ___PRM(124,___G__23__23_stderr_2d_port)
#define ___GLO__23__23_stdin_2d_port ___GLO(125,___G__23__23_stdin_2d_port)
#define ___PRM__23__23_stdin_2d_port ___PRM(125,___G__23__23_stdin_2d_port)
#define ___GLO__23__23_stdout_2d_port ___GLO(126,___G__23__23_stdout_2d_port)
#define ___PRM__23__23_stdout_2d_port ___PRM(126,___G__23__23_stdout_2d_port)
#define ___GLO__23__23_string_2d__3e_symbol ___GLO(127,___G__23__23_string_2d__3e_symbol)
#define ___PRM__23__23_string_2d__3e_symbol ___PRM(127,___G__23__23_string_2d__3e_symbol)
#define ___GLO__23__23_string_2d__3e_uninterned_2d_symbol ___GLO(128,___G__23__23_string_2d__3e_uninterned_2d_symbol)
#define ___PRM__23__23_string_2d__3e_uninterned_2d_symbol ___PRM(128,___G__23__23_string_2d__3e_uninterned_2d_symbol)
#define ___GLO__23__23_string_2d_append ___GLO(129,___G__23__23_string_2d_append)
#define ___PRM__23__23_string_2d_append ___PRM(129,___G__23__23_string_2d_append)
#define ___GLO__23__23_string_3d__3f_ ___GLO(130,___G__23__23_string_3d__3f_)
#define ___PRM__23__23_string_3d__3f_ ___PRM(130,___G__23__23_string_3d__3f_)
#define ___GLO__23__23_structure_2d_copy ___GLO(131,___G__23__23_structure_2d_copy)
#define ___PRM__23__23_structure_2d_copy ___PRM(131,___G__23__23_structure_2d_copy)
#define ___GLO__23__23_substring ___GLO(132,___G__23__23_substring)
#define ___PRM__23__23_substring ___PRM(132,___G__23__23_substring)
#define ___GLO__23__23_substring_2d_move_21_ ___GLO(133,___G__23__23_substring_2d_move_21_)
#define ___PRM__23__23_substring_2d_move_21_ ___PRM(133,___G__23__23_substring_2d_move_21_)
#define ___GLO__23__23_symbol_2d__3e_string ___GLO(134,___G__23__23_symbol_2d__3e_string)
#define ___PRM__23__23_symbol_2d__3e_string ___PRM(134,___G__23__23_symbol_2d__3e_string)
#define ___GLO__23__23_type_2d_type ___GLO(135,___G__23__23_type_2d_type)
#define ___PRM__23__23_type_2d_type ___PRM(135,___G__23__23_type_2d_type)
#define ___GLO__23__23_vector_2d__3e_list ___GLO(136,___G__23__23_vector_2d__3e_list)
#define ___PRM__23__23_vector_2d__3e_list ___PRM(136,___G__23__23_vector_2d__3e_list)
#define ___GLO__23__23_write ___GLO(137,___G__23__23_write)
#define ___PRM__23__23_write ___PRM(137,___G__23__23_write)
#define ___GLO_car ___GLO(138,___G_car)
#define ___PRM_car ___PRM(138,___G_car)
#define ___GLO_cdr ___GLO(139,___G_cdr)
#define ___PRM_cdr ___PRM(139,___G_cdr)
#define ___GLO_char_2d__3e_integer ___GLO(140,___G_char_2d__3e_integer)
#define ___PRM_char_2d__3e_integer ___PRM(140,___G_char_2d__3e_integer)
#define ___GLO_char_3f_ ___GLO(141,___G_char_3f_)
#define ___PRM_char_3f_ ___PRM(141,___G_char_3f_)
#define ___GLO_close_2d_port ___GLO(142,___G_close_2d_port)
#define ___PRM_close_2d_port ___PRM(142,___G_close_2d_port)
#define ___GLO_cons ___GLO(143,___G_cons)
#define ___PRM_cons ___PRM(143,___G_cons)
#define ___GLO_current_2d_time ___GLO(144,___G_current_2d_time)
#define ___PRM_current_2d_time ___PRM(144,___G_current_2d_time)
#define ___GLO_display_2d_exception ___GLO(145,___G_display_2d_exception)
#define ___PRM_display_2d_exception ___PRM(145,___G_display_2d_exception)
#define ___GLO_divide_2d_by_2d_zero_2d_exception_2d_arguments ___GLO(146,___G_divide_2d_by_2d_zero_2d_exception_2d_arguments)
#define ___PRM_divide_2d_by_2d_zero_2d_exception_2d_arguments ___PRM(146,___G_divide_2d_by_2d_zero_2d_exception_2d_arguments)
#define ___GLO_divide_2d_by_2d_zero_2d_exception_2d_procedure ___GLO(147,___G_divide_2d_by_2d_zero_2d_exception_2d_procedure)
#define ___PRM_divide_2d_by_2d_zero_2d_exception_2d_procedure ___PRM(147,___G_divide_2d_by_2d_zero_2d_exception_2d_procedure)
#define ___GLO_divide_2d_by_2d_zero_2d_exception_3f_ ___GLO(148,___G_divide_2d_by_2d_zero_2d_exception_3f_)
#define ___PRM_divide_2d_by_2d_zero_2d_exception_3f_ ___PRM(148,___G_divide_2d_by_2d_zero_2d_exception_3f_)
#define ___GLO_eq_3f_ ___GLO(149,___G_eq_3f_)
#define ___PRM_eq_3f_ ___PRM(149,___G_eq_3f_)
#define ___GLO_error ___GLO(150,___G_error)
#define ___PRM_error ___PRM(150,___G_error)
#define ___GLO_force_2d_output ___GLO(151,___G_force_2d_output)
#define ___PRM_force_2d_output ___PRM(151,___G_force_2d_output)
#define ___GLO_integer_2d__3e_char ___GLO(152,___G_integer_2d__3e_char)
#define ___PRM_integer_2d__3e_char ___PRM(152,___G_integer_2d__3e_char)
#define ___GLO_make_2d_vector ___GLO(153,___G_make_2d_vector)
#define ___PRM_make_2d_vector ___PRM(153,___G_make_2d_vector)
#define ___GLO_nonprocedure_2d_operator_2d_exception_2d_arguments ___GLO(154,___G_nonprocedure_2d_operator_2d_exception_2d_arguments)
#define ___PRM_nonprocedure_2d_operator_2d_exception_2d_arguments ___PRM(154,___G_nonprocedure_2d_operator_2d_exception_2d_arguments)
#define ___GLO_nonprocedure_2d_operator_2d_exception_2d_operator ___GLO(155,___G_nonprocedure_2d_operator_2d_exception_2d_operator)
#define ___PRM_nonprocedure_2d_operator_2d_exception_2d_operator ___PRM(155,___G_nonprocedure_2d_operator_2d_exception_2d_operator)
#define ___GLO_nonprocedure_2d_operator_2d_exception_3f_ ___GLO(156,___G_nonprocedure_2d_operator_2d_exception_3f_)
#define ___PRM_nonprocedure_2d_operator_2d_exception_3f_ ___PRM(156,___G_nonprocedure_2d_operator_2d_exception_3f_)
#define ___GLO_null_3f_ ___GLO(157,___G_null_3f_)
#define ___PRM_null_3f_ ___PRM(157,___G_null_3f_)
#define ___GLO_open_2d_input_2d_file ___GLO(158,___G_open_2d_input_2d_file)
#define ___PRM_open_2d_input_2d_file ___PRM(158,___G_open_2d_input_2d_file)
#define ___GLO_open_2d_output_2d_file ___GLO(159,___G_open_2d_output_2d_file)
#define ___PRM_open_2d_output_2d_file ___PRM(159,___G_open_2d_output_2d_file)
#define ___GLO_pair_3f_ ___GLO(160,___G_pair_3f_)
#define ___PRM_pair_3f_ ___PRM(160,___G_pair_3f_)
#define ___GLO_procedure_3f_ ___GLO(161,___G_procedure_3f_)
#define ___PRM_procedure_3f_ ___PRM(161,___G_procedure_3f_)
#define ___GLO_range_2d_exception_2d_arguments ___GLO(162,___G_range_2d_exception_2d_arguments)
#define ___PRM_range_2d_exception_2d_arguments ___PRM(162,___G_range_2d_exception_2d_arguments)
#define ___GLO_range_2d_exception_2d_procedure ___GLO(163,___G_range_2d_exception_2d_procedure)
#define ___PRM_range_2d_exception_2d_procedure ___PRM(163,___G_range_2d_exception_2d_procedure)
#define ___GLO_range_2d_exception_3f_ ___GLO(164,___G_range_2d_exception_3f_)
#define ___PRM_range_2d_exception_3f_ ___PRM(164,___G_range_2d_exception_3f_)
#define ___GLO_read_2d_subu8vector ___GLO(165,___G_read_2d_subu8vector)
#define ___PRM_read_2d_subu8vector ___PRM(165,___G_read_2d_subu8vector)
#define ___GLO_set_2d_car_21_ ___GLO(166,___G_set_2d_car_21_)
#define ___PRM_set_2d_car_21_ ___PRM(166,___G_set_2d_car_21_)
#define ___GLO_set_2d_cdr_21_ ___GLO(167,___G_set_2d_cdr_21_)
#define ___PRM_set_2d_cdr_21_ ___PRM(167,___G_set_2d_cdr_21_)
#define ___GLO_string_2d__3e_symbol ___GLO(168,___G_string_2d__3e_symbol)
#define ___PRM_string_2d__3e_symbol ___PRM(168,___G_string_2d__3e_symbol)
#define ___GLO_string_2d__3e_uninterned_2d_symbol ___GLO(169,___G_string_2d__3e_uninterned_2d_symbol)
#define ___PRM_string_2d__3e_uninterned_2d_symbol ___PRM(169,___G_string_2d__3e_uninterned_2d_symbol)
#define ___GLO_string_2d_length ___GLO(170,___G_string_2d_length)
#define ___PRM_string_2d_length ___PRM(170,___G_string_2d_length)
#define ___GLO_string_3f_ ___GLO(171,___G_string_3f_)
#define ___PRM_string_3f_ ___PRM(171,___G_string_3f_)
#define ___GLO_symbol_3f_ ___GLO(172,___G_symbol_3f_)
#define ___PRM_symbol_3f_ ___PRM(172,___G_symbol_3f_)
#define ___GLO_time_2d__3e_seconds ___GLO(173,___G_time_2d__3e_seconds)
#define ___PRM_time_2d__3e_seconds ___PRM(173,___G_time_2d__3e_seconds)
#define ___GLO_type_2d_exception_2d_arguments ___GLO(174,___G_type_2d_exception_2d_arguments)
#define ___PRM_type_2d_exception_2d_arguments ___PRM(174,___G_type_2d_exception_2d_arguments)
#define ___GLO_type_2d_exception_2d_procedure ___GLO(175,___G_type_2d_exception_2d_procedure)
#define ___PRM_type_2d_exception_2d_procedure ___PRM(175,___G_type_2d_exception_2d_procedure)
#define ___GLO_type_2d_exception_3f_ ___GLO(176,___G_type_2d_exception_3f_)
#define ___PRM_type_2d_exception_3f_ ___PRM(176,___G_type_2d_exception_3f_)
#define ___GLO_unbound_2d_global_2d_exception_2d_variable ___GLO(177,___G_unbound_2d_global_2d_exception_2d_variable)
#define ___PRM_unbound_2d_global_2d_exception_2d_variable ___PRM(177,___G_unbound_2d_global_2d_exception_2d_variable)
#define ___GLO_unbound_2d_global_2d_exception_3f_ ___GLO(178,___G_unbound_2d_global_2d_exception_3f_)
#define ___PRM_unbound_2d_global_2d_exception_3f_ ___PRM(178,___G_unbound_2d_global_2d_exception_3f_)
#define ___GLO_vector ___GLO(179,___G_vector)
#define ___PRM_vector ___PRM(179,___G_vector)
#define ___GLO_vector_2d_length ___GLO(180,___G_vector_2d_length)
#define ___PRM_vector_2d_length ___PRM(180,___G_vector_2d_length)
#define ___GLO_vector_2d_ref ___GLO(181,___G_vector_2d_ref)
#define ___PRM_vector_2d_ref ___PRM(181,___G_vector_2d_ref)
#define ___GLO_vector_2d_set_21_ ___GLO(182,___G_vector_2d_set_21_)
#define ___PRM_vector_2d_set_21_ ___PRM(182,___G_vector_2d_set_21_)
#define ___GLO_vector_3f_ ___GLO(183,___G_vector_3f_)
#define ___PRM_vector_3f_ ___PRM(183,___G_vector_3f_)
#define ___GLO_void ___GLO(184,___G_void)
#define ___PRM_void ___PRM(184,___G_void)
#define ___GLO_with_2d_exception_2d_catcher ___GLO(185,___G_with_2d_exception_2d_catcher)
#define ___PRM_with_2d_exception_2d_catcher ___PRM(185,___G_with_2d_exception_2d_catcher)
#define ___GLO_with_2d_exception_2d_handler ___GLO(186,___G_with_2d_exception_2d_handler)
#define ___PRM_with_2d_exception_2d_handler ___PRM(186,___G_with_2d_exception_2d_handler)
#define ___GLO_write_2d_subu8vector ___GLO(187,___G_write_2d_subu8vector)
#define ___PRM_write_2d_subu8vector ___PRM(187,___G_write_2d_subu8vector)
#define ___GLO_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments ___GLO(188,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments)
#define ___PRM_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments ___PRM(188,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments)
#define ___GLO_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure ___GLO(189,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure)
#define ___PRM_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure ___PRM(189,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure)
#define ___GLO_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_ ___GLO(190,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_)
#define ___PRM_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_ ___PRM(190,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_)

___DEF_SUB_BIGFIX(___X0,2UL)
               ___BIGFIX2(-0x1L,0xfffffffL)
               ___BIGFIX0
___DEF_SUB_STR(___X1,12UL)
               ___STR8(35,35,116,121,112,101,45,49)
               ___STR4(45,114,101,99)
___DEF_SUB_VEC(___X2,3UL)
               ___VEC1(___REF_SYM(23,___S_fields))
               ___VEC1(___REF_FIX(0))
               ___VEC1(___REF_FAL)
               ___VEC0
___DEF_SUB_STR(___X3,59UL)
               ___STR8(116,104,105,115,32,118,101,114)
               ___STR8(115,105,111,110,32,111,102,32)
               ___STR8(71,97,109,98,105,116,32,100)
               ___STR8(111,101,115,32,110,111,116,32)
               ___STR8(104,97,118,101,32,54,49,45)
               ___STR8(98,105,116,32,102,105,120,110)
               ___STR8(117,109,115,32,108,105,107,101)
               ___STR3(32,117,115)
___DEF_SUB_STR(___X4,2UL)
               ___STR2(117,35)
___DEF_SUB_STR(___X5,2UL)
               ___STR2(117,35)
___DEF_SUB_BIGFIX(___X6,2UL)
               ___BIGFIX2(-0x1L,0x0L)
               ___BIGFIX0
___DEF_SUB_VEC(___X7,6UL)
               ___VEC1(___REF_SUB(8))
               ___VEC1(___REF_SUB(9))
               ___VEC1(___REF_NUL)
               ___VEC1(___REF_FIX(1))
               ___VEC1(___REF_PRC(1))
               ___VEC1(___REF_FAL)
               ___VEC0
___DEF_SUB_VEC(___X8,1UL)
               ___VEC1(___REF_SYM(53,___S_shim))
               ___VEC0
___DEF_SUB_VEC(___X9,0UL)
               ___VEC0

___BEGIN_SUB
 ___DEF_SUB(___X0)
,___DEF_SUB(___X1)
,___DEF_SUB(___X2)
,___DEF_SUB(___X3)
,___DEF_SUB(___X4)
,___DEF_SUB(___X5)
,___DEF_SUB(___X6)
,___DEF_SUB(___X7)
,___DEF_SUB(___X8)
,___DEF_SUB(___X9)
___END_SUB



#undef ___MD_ALL
#define ___MD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4 ___D_F64(___F64V1) ___D_F64( \
___F64V2) ___D_F64(___F64V3)
#undef ___MR_ALL
#define ___MR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___MW_ALL
#define ___MW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_M_COD
___BEGIN_M_HLBL
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_shim_23_)
___DEF_M_HLBL(___L1_shim_23_)
___DEF_M_HLBL(___L2_shim_23_)
___DEF_M_HLBL(___L3_shim_23_)
___DEF_M_HLBL(___L4_shim_23_)
___DEF_M_HLBL(___L5_shim_23_)
___DEF_M_HLBL(___L6_shim_23_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_bound_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_user_2d_var)
___DEF_M_HLBL(___L1_user_2d_var)
___DEF_M_HLBL(___L2_user_2d_var)
___DEF_M_HLBL(___L3_user_2d_var)
___DEF_M_HLBL(___L4_user_2d_var)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_trap)
___DEF_M_HLBL(___L1_trap)
___DEF_M_HLBL(___L2_trap)
___DEF_M_HLBL(___L3_trap)
___DEF_M_HLBL(___L4_trap)
___DEF_M_HLBL(___L5_trap)
___DEF_M_HLBL(___L6_trap)
___DEF_M_HLBL(___L7_trap)
___DEF_M_HLBL(___L8_trap)
___DEF_M_HLBL(___L9_trap)
___DEF_M_HLBL(___L10_trap)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_with_2d_traps)
___DEF_M_HLBL(___L1_with_2d_traps)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_translate)
___DEF_M_HLBL(___L1_translate)
___DEF_M_HLBL(___L2_translate)
___DEF_M_HLBL(___L3_translate)
___DEF_M_HLBL(___L4_translate)
___DEF_M_HLBL(___L5_translate)
___DEF_M_HLBL(___L6_translate)
___DEF_M_HLBL(___L7_translate)
___DEF_M_HLBL(___L8_translate)
___DEF_M_HLBL(___L9_translate)
___DEF_M_HLBL(___L10_translate)
___DEF_M_HLBL(___L11_translate)
___DEF_M_HLBL(___L12_translate)
___DEF_M_HLBL(___L13_translate)
___DEF_M_HLBL(___L14_translate)
___DEF_M_HLBL(___L15_translate)
___DEF_M_HLBL(___L16_translate)
___DEF_M_HLBL(___L17_translate)
___DEF_M_HLBL(___L18_translate)
___DEF_M_HLBL(___L19_translate)
___DEF_M_HLBL(___L20_translate)
___DEF_M_HLBL(___L21_translate)
___DEF_M_HLBL(___L22_translate)
___DEF_M_HLBL(___L23_translate)
___DEF_M_HLBL(___L24_translate)
___DEF_M_HLBL(___L25_translate)
___DEF_M_HLBL(___L26_translate)
___DEF_M_HLBL(___L27_translate)
___DEF_M_HLBL(___L28_translate)
___DEF_M_HLBL(___L29_translate)
___DEF_M_HLBL(___L30_translate)
___DEF_M_HLBL(___L31_translate)
___DEF_M_HLBL(___L32_translate)
___DEF_M_HLBL(___L33_translate)
___DEF_M_HLBL(___L34_translate)
___DEF_M_HLBL(___L35_translate)
___DEF_M_HLBL(___L36_translate)
___DEF_M_HLBL(___L37_translate)
___DEF_M_HLBL(___L38_translate)
___DEF_M_HLBL(___L39_translate)
___DEF_M_HLBL(___L40_translate)
___DEF_M_HLBL(___L41_translate)
___DEF_M_HLBL(___L42_translate)
___DEF_M_HLBL(___L43_translate)
___DEF_M_HLBL(___L44_translate)
___DEF_M_HLBL(___L45_translate)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_fix_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0__2d__3e_fl)
___DEF_M_HLBL(___L1__2d__3e_fl)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_num_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_op_2b_)
___DEF_M_HLBL(___L1_op_2b_)
___DEF_M_HLBL(___L2_op_2b_)
___DEF_M_HLBL(___L3_op_2b_)
___DEF_M_HLBL(___L4_op_2b_)
___DEF_M_HLBL(___L5_op_2b_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__2b_)
___DEF_M_HLBL(___L1_u_23__2b_)
___DEF_M_HLBL(___L2_u_23__2b_)
___DEF_M_HLBL(___L3_u_23__2b_)
___DEF_M_HLBL(___L4_u_23__2b_)
___DEF_M_HLBL(___L5_u_23__2b_)
___DEF_M_HLBL(___L6_u_23__2b_)
___DEF_M_HLBL(___L7_u_23__2b_)
___DEF_M_HLBL(___L8_u_23__2b_)
___DEF_M_HLBL(___L9_u_23__2b_)
___DEF_M_HLBL(___L10_u_23__2b_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_op_2d_)
___DEF_M_HLBL(___L1_op_2d_)
___DEF_M_HLBL(___L2_op_2d_)
___DEF_M_HLBL(___L3_op_2d_)
___DEF_M_HLBL(___L4_op_2d_)
___DEF_M_HLBL(___L5_op_2d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__2d_)
___DEF_M_HLBL(___L1_u_23__2d_)
___DEF_M_HLBL(___L2_u_23__2d_)
___DEF_M_HLBL(___L3_u_23__2d_)
___DEF_M_HLBL(___L4_u_23__2d_)
___DEF_M_HLBL(___L5_u_23__2d_)
___DEF_M_HLBL(___L6_u_23__2d_)
___DEF_M_HLBL(___L7_u_23__2d_)
___DEF_M_HLBL(___L8_u_23__2d_)
___DEF_M_HLBL(___L9_u_23__2d_)
___DEF_M_HLBL(___L10_u_23__2d_)
___DEF_M_HLBL(___L11_u_23__2d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_op_2a_)
___DEF_M_HLBL(___L1_op_2a_)
___DEF_M_HLBL(___L2_op_2a_)
___DEF_M_HLBL(___L3_op_2a_)
___DEF_M_HLBL(___L4_op_2a_)
___DEF_M_HLBL(___L5_op_2a_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__2a_)
___DEF_M_HLBL(___L1_u_23__2a_)
___DEF_M_HLBL(___L2_u_23__2a_)
___DEF_M_HLBL(___L3_u_23__2a_)
___DEF_M_HLBL(___L4_u_23__2a_)
___DEF_M_HLBL(___L5_u_23__2a_)
___DEF_M_HLBL(___L6_u_23__2a_)
___DEF_M_HLBL(___L7_u_23__2a_)
___DEF_M_HLBL(___L8_u_23__2a_)
___DEF_M_HLBL(___L9_u_23__2a_)
___DEF_M_HLBL(___L10_u_23__2a_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_fxdiv)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__2f_)
___DEF_M_HLBL(___L1_u_23__2f_)
___DEF_M_HLBL(___L2_u_23__2f_)
___DEF_M_HLBL(___L3_u_23__2f_)
___DEF_M_HLBL(___L4_u_23__2f_)
___DEF_M_HLBL(___L5_u_23__2f_)
___DEF_M_HLBL(___L6_u_23__2f_)
___DEF_M_HLBL(___L7_u_23__2f_)
___DEF_M_HLBL(___L8_u_23__2f_)
___DEF_M_HLBL(___L9_u_23__2f_)
___DEF_M_HLBL(___L10_u_23__2f_)
___DEF_M_HLBL(___L11_u_23__2f_)
___DEF_M_HLBL(___L12_u_23__2f_)
___DEF_M_HLBL(___L13_u_23__2f_)
___DEF_M_HLBL(___L14_u_23__2f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__3d_)
___DEF_M_HLBL(___L1_u_23__3d_)
___DEF_M_HLBL(___L2_u_23__3d_)
___DEF_M_HLBL(___L3_u_23__3d_)
___DEF_M_HLBL(___L4_u_23__3d_)
___DEF_M_HLBL(___L5_u_23__3d_)
___DEF_M_HLBL(___L6_u_23__3d_)
___DEF_M_HLBL(___L7_u_23__3d_)
___DEF_M_HLBL(___L8_u_23__3d_)
___DEF_M_HLBL(___L9_u_23__3d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__3c_)
___DEF_M_HLBL(___L1_u_23__3c_)
___DEF_M_HLBL(___L2_u_23__3c_)
___DEF_M_HLBL(___L3_u_23__3c_)
___DEF_M_HLBL(___L4_u_23__3c_)
___DEF_M_HLBL(___L5_u_23__3c_)
___DEF_M_HLBL(___L6_u_23__3c_)
___DEF_M_HLBL(___L7_u_23__3c_)
___DEF_M_HLBL(___L8_u_23__3c_)
___DEF_M_HLBL(___L9_u_23__3c_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__3e_)
___DEF_M_HLBL(___L1_u_23__3e_)
___DEF_M_HLBL(___L2_u_23__3e_)
___DEF_M_HLBL(___L3_u_23__3e_)
___DEF_M_HLBL(___L4_u_23__3e_)
___DEF_M_HLBL(___L5_u_23__3e_)
___DEF_M_HLBL(___L6_u_23__3e_)
___DEF_M_HLBL(___L7_u_23__3e_)
___DEF_M_HLBL(___L8_u_23__3e_)
___DEF_M_HLBL(___L9_u_23__3e_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__3c__3d_)
___DEF_M_HLBL(___L1_u_23__3c__3d_)
___DEF_M_HLBL(___L2_u_23__3c__3d_)
___DEF_M_HLBL(___L3_u_23__3c__3d_)
___DEF_M_HLBL(___L4_u_23__3c__3d_)
___DEF_M_HLBL(___L5_u_23__3c__3d_)
___DEF_M_HLBL(___L6_u_23__3c__3d_)
___DEF_M_HLBL(___L7_u_23__3c__3d_)
___DEF_M_HLBL(___L8_u_23__3c__3d_)
___DEF_M_HLBL(___L9_u_23__3c__3d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__3e__3d_)
___DEF_M_HLBL(___L1_u_23__3e__3d_)
___DEF_M_HLBL(___L2_u_23__3e__3d_)
___DEF_M_HLBL(___L3_u_23__3e__3d_)
___DEF_M_HLBL(___L4_u_23__3e__3d_)
___DEF_M_HLBL(___L5_u_23__3e__3d_)
___DEF_M_HLBL(___L6_u_23__3e__3d_)
___DEF_M_HLBL(___L7_u_23__3e__3d_)
___DEF_M_HLBL(___L8_u_23__3e__3d_)
___DEF_M_HLBL(___L9_u_23__3e__3d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L1_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L2_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L3_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L4_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L5_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L6_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L7_u_23_bitwise_2d_and)
___DEF_M_HLBL(___L8_u_23_bitwise_2d_and)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L1_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L2_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L3_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L4_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L5_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L6_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L7_u_23_bitwise_2d_or)
___DEF_M_HLBL(___L8_u_23_bitwise_2d_or)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L1_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L2_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L3_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L4_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L5_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L6_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L7_u_23_bitwise_2d_xor)
___DEF_M_HLBL(___L8_u_23_bitwise_2d_xor)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_quotient)
___DEF_M_HLBL(___L1_u_23_quotient)
___DEF_M_HLBL(___L2_u_23_quotient)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_remainder)
___DEF_M_HLBL(___L1_u_23_remainder)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_shift_2d_left)
___DEF_M_HLBL(___L1_u_23_shift_2d_left)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_shift_2d_right)
___DEF_M_HLBL(___L1_u_23_shift_2d_right)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_wrap_2b_)
___DEF_M_HLBL(___L1_u_23_wrap_2b_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_wrap_2d_)
___DEF_M_HLBL(___L1_u_23_wrap_2d_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_wrap_2a_)
___DEF_M_HLBL(___L1_u_23_wrap_2a_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_fixnum_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flonum_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_fixnum_2d__3e_flonum)
___DEF_M_HLBL(___L1_u_23_fixnum_2d__3e_flonum)
___DEF_M_HLBL(___L2_u_23_fixnum_2d__3e_flonum)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flonum_2d__3e_fixnum)
___DEF_M_HLBL(___L1_u_23_flonum_2d__3e_fixnum)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flsqrt)
___DEF_M_HLBL(___L1_u_23_flsqrt)
___DEF_M_HLBL(___L2_u_23_flsqrt)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flfloor)
___DEF_M_HLBL(___L1_u_23_flfloor)
___DEF_M_HLBL(___L2_u_23_flfloor)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flonum_2d_high)
___DEF_M_HLBL(___L1_u_23_flonum_2d_high)
___DEF_M_HLBL(___L2_u_23_flonum_2d_high)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_flonum_2d_low)
___DEF_M_HLBL(___L1_u_23_flonum_2d_low)
___DEF_M_HLBL(___L2_u_23_flonum_2d_low)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_make_2d_flonum)
___DEF_M_HLBL(___L1_u_23_make_2d_flonum)
___DEF_M_HLBL(___L2_u_23_make_2d_flonum)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_index_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_range_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_byte_2d_ref)
___DEF_M_HLBL(___L1_u_23_byte_2d_ref)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_byte_2d_set_21_)
___DEF_M_HLBL(___L1_u_23_byte_2d_set_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_make_2d_string)
___DEF_M_HLBL(___L1_u_23_make_2d_string)
___DEF_M_HLBL(___L2_u_23_make_2d_string)
___DEF_M_HLBL(___L3_u_23_make_2d_string)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_string_2d_copy_21_)
___DEF_M_HLBL(___L1_u_23_string_2d_copy_21_)
___DEF_M_HLBL(___L2_u_23_string_2d_copy_21_)
___DEF_M_HLBL(___L3_u_23_string_2d_copy_21_)
___DEF_M_HLBL(___L4_u_23_string_2d_copy_21_)
___DEF_M_HLBL(___L5_u_23_string_2d_copy_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_string_3d__3f_)
___DEF_M_HLBL(___L1_u_23_string_3d__3f_)
___DEF_M_HLBL(___L2_u_23_string_3d__3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_string_2d_hash)
___DEF_M_HLBL(___L1_u_23_string_2d_hash)
___DEF_M_HLBL(___L2_u_23_string_2d_hash)
___DEF_M_HLBL(___L3_u_23_string_2d_hash)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_closure_2d_parts)
___DEF_M_HLBL(___L1_u_23__25_closure_2d_parts)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_symbol_2d_name)
___DEF_M_HLBL(___L1_u_23_symbol_2d_name)
___DEF_M_HLBL(___L2_u_23_symbol_2d_name)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_symbol_2d_hash)
___DEF_M_HLBL(___L1_u_23_symbol_2d_hash)
___DEF_M_HLBL(___L2_u_23_symbol_2d_hash)
___DEF_M_HLBL(___L3_u_23_symbol_2d_hash)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_symbol_2d_bound_3f_)
___DEF_M_HLBL(___L1_u_23_symbol_2d_bound_3f_)
___DEF_M_HLBL(___L2_u_23_symbol_2d_bound_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_symbol_2d_value)
___DEF_M_HLBL(___L1_u_23_symbol_2d_value)
___DEF_M_HLBL(___L2_u_23_symbol_2d_value)
___DEF_M_HLBL(___L3_u_23_symbol_2d_value)
___DEF_M_HLBL(___L4_u_23_symbol_2d_value)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_set_2d_symbol_2d_value_21_)
___DEF_M_HLBL(___L1_u_23_set_2d_symbol_2d_value_21_)
___DEF_M_HLBL(___L2_u_23_set_2d_symbol_2d_value_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_make_2d_rec)
___DEF_M_HLBL(___L1_make_2d_rec)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_rec_2d_copy)
___DEF_M_HLBL(___L1_rec_2d_copy)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_rec_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_rec_2d_fields)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_rec_2d_fields_2d_set_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_rec_2d_fields_2d_set)
___DEF_M_HLBL(___L1_rec_2d_fields_2d_set)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_record_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_record)
___DEF_M_HLBL(___L1_u_23__25_record)
___DEF_M_HLBL(___L2_u_23__25_record)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_record_3f_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_record_2d_ref)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_record_2d_set_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_port)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_read)
___DEF_M_HLBL(___L1_u_23__25_read)
___DEF_M_HLBL(___L2_u_23__25_read)
___DEF_M_HLBL(___L3_u_23__25_read)
___DEF_M_HLBL(___L4_u_23__25_read)
___DEF_M_HLBL(___L5_u_23__25_read)
___DEF_M_HLBL(___L6_u_23__25_read)
___DEF_M_HLBL(___L7_u_23__25_read)
___DEF_M_HLBL(___L8_u_23__25_read)
___DEF_M_HLBL(___L9_u_23__25_read)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_write)
___DEF_M_HLBL(___L1_u_23__25_write)
___DEF_M_HLBL(___L2_u_23__25_write)
___DEF_M_HLBL(___L3_u_23__25_write)
___DEF_M_HLBL(___L4_u_23__25_write)
___DEF_M_HLBL(___L5_u_23__25_write)
___DEF_M_HLBL(___L6_u_23__25_write)
___DEF_M_HLBL(___L7_u_23__25_write)
___DEF_M_HLBL(___L8_u_23__25_write)
___DEF_M_HLBL(___L9_u_23__25_write)
___DEF_M_HLBL(___L10_u_23__25_write)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_open)
___DEF_M_HLBL(___L1_u_23__25_open)
___DEF_M_HLBL(___L2_u_23__25_open)
___DEF_M_HLBL(___L3_u_23__25_open)
___DEF_M_HLBL(___L4_u_23__25_open)
___DEF_M_HLBL(___L5_u_23__25_open)
___DEF_M_HLBL(___L6_u_23__25_open)
___DEF_M_HLBL(___L7_u_23__25_open)
___DEF_M_HLBL(___L8_u_23__25_open)
___DEF_M_HLBL(___L9_u_23__25_open)
___DEF_M_HLBL(___L10_u_23__25_open)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_close)
___DEF_M_HLBL(___L1_u_23__25_close)
___DEF_M_HLBL(___L2_u_23__25_close)
___DEF_M_HLBL(___L3_u_23__25_close)
___DEF_M_HLBL(___L4_u_23__25_close)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_exit)
___DEF_M_HLBL(___L1_u_23__25_exit)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_clock)
___DEF_M_HLBL(___L1_u_23__25_clock)
___DEF_M_HLBL(___L2_u_23__25_clock)
___DEF_M_HLBL(___L3_u_23__25_clock)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_eof_2d_object)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_apply)
___DEF_M_HLBL(___L1_u_23_apply)
___DEF_M_HLBL(___L2_u_23_apply)
___DEF_M_HLBL(___L3_u_23_apply)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_dynamic)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_thread)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23__25_set_2d_dynamic_21_)
___DEF_M_HLBL_INTRO
___DEF_M_HLBL(___L0_u_23_call_2f_cc)
___DEF_M_HLBL(___L1_u_23_call_2f_cc)
___DEF_M_HLBL(___L2_u_23_call_2f_cc)
___DEF_M_HLBL(___L3_u_23_call_2f_cc)
___DEF_M_HLBL(___L4_u_23_call_2f_cc)
___DEF_M_HLBL(___L5_u_23_call_2f_cc)
___DEF_M_HLBL(___L6_u_23_call_2f_cc)
___END_M_HLBL

___BEGIN_M_SW

#undef ___PH_PROC
#define ___PH_PROC ___H_shim_23_
#undef ___PH_LBL0
#define ___PH_LBL0 1
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_shim_23_)
___DEF_P_HLBL(___L1_shim_23_)
___DEF_P_HLBL(___L2_shim_23_)
___DEF_P_HLBL(___L3_shim_23_)
___DEF_P_HLBL(___L4_shim_23_)
___DEF_P_HLBL(___L5_shim_23_)
___DEF_P_HLBL(___L6_shim_23_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_shim_23_)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(0,0,0,0)
___DEF_GLBL(___L_shim_23_)
   ___SET_STK(1,___R0)
   ___SET_R1(___SYM__25_trap)
   ___ADJFP(4)
   ___POLL(1)
___DEF_SLBL(1,___L1_shim_23_)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(11),___L_user_2d_var)
___DEF_SLBL(2,___L2_shim_23_)
   ___SET_GLO(25,___G_trap_2d_var,___R1)
   ___SET_GLO(9,___G_max_2d_fix,___BIGFIX(0,1152921504606846975LL))
   ___IF(___EQP(___GLO__23__23_max_2d_fixnum,___BIGFIX(0,1152921504606846975LL)))
   ___GOTO(___L7_shim_23_)
   ___END_IF
   ___GOTO(___L8_shim_23_)
___DEF_SLBL(3,___L3_shim_23_)
___DEF_GLBL(___L7_shim_23_)
   ___SET_R1(___CONS(___SYM_absent,___NUL))
   ___SET_GLO(2,___G_absent,___R1)
   ___SET_GLO(87,___G_u_23_string_2d__3e_symbol,___PRM_string_2d__3e_symbol)
   ___SET_GLO(74,___G_u_23_make_2d_symbol,___PRM_string_2d__3e_uninterned_2d_symbol)
   ___SET_R1(___SUB(1))
   ___SET_R0(___LBL(5))
   ___CHECK_HEAP(4,4096)
___DEF_SLBL(4,___L4_shim_23_)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_string_2d__3e_uninterned_2d_symbol)
___DEF_SLBL(5,___L5_shim_23_)
   ___BEGIN_ALLOC_STRUCTURE(6UL)
   ___ADD_STRUCTURE_ELEM(0,___GLO__23__23_type_2d_type)
   ___ADD_STRUCTURE_ELEM(1,___R1)
   ___ADD_STRUCTURE_ELEM(2,___SYM_rec)
   ___ADD_STRUCTURE_ELEM(3,___FIX(8L))
   ___ADD_STRUCTURE_ELEM(4,___FAL)
   ___ADD_STRUCTURE_ELEM(5,___SUB(2))
   ___END_ALLOC_STRUCTURE(6)
   ___SET_R1(___GET_STRUCTURE(6))
   ___SET_GLO(0,___G__23__23_type_2d_1_2d_rec,___R1)
   ___BEGIN_ALLOC_VECTOR(3UL)
   ___ADD_VECTOR_ELEM(0,___GLO__23__23_stdin_2d_port)
   ___ADD_VECTOR_ELEM(1,___GLO__23__23_stdout_2d_port)
   ___ADD_VECTOR_ELEM(2,___GLO__23__23_stderr_2d_port)
   ___END_ALLOC_VECTOR(3)
   ___SET_R1(___GET_VECTOR(3))
   ___SET_GLO(15,___G_ports,___R1)
   ___SET_GLO(60,___G_u_23_cons,___PRM_cons)
   ___SET_GLO(56,___G_u_23_car,___PRM_car)
   ___SET_GLO(57,___G_u_23_cdr,___PRM_cdr)
   ___SET_GLO(82,___G_u_23_set_2d_car_21_,___PRM_set_2d_car_21_)
   ___SET_GLO(83,___G_u_23_set_2d_cdr_21_,___PRM_set_2d_cdr_21_)
   ___SET_GLO(62,___G_u_23_eq_3f_,___PRM_eq_3f_)
   ___SET_GLO(77,___G_u_23_pair_3f_,___PRM_pair_3f_)
   ___SET_GLO(76,___G_u_23_null_3f_,___PRM_null_3f_)
   ___SET_GLO(59,___G_u_23_char_3f_,___PRM_char_3f_)
   ___SET_GLO(97,___G_u_23_symbol_3f_,___PRM_symbol_3f_)
   ___SET_GLO(92,___G_u_23_string_3f_,___PRM_string_3f_)
   ___SET_GLO(102,___G_u_23_vector_3f_,___PRM_vector_3f_)
   ___SET_GLO(78,___G_u_23_procedure_3f_,___PRM_procedure_3f_)
   ___SET_GLO(58,___G_u_23_char_2d__3e_integer,___PRM_char_2d__3e_integer)
   ___SET_GLO(71,___G_u_23_integer_2d__3e_char,___PRM_integer_2d__3e_char)
   ___SET_GLO(90,___G_u_23_string_2d_length,___PRM_string_2d_length)
   ___SET_GLO(99,___G_u_23_vector_2d_length,___PRM_vector_2d_length)
   ___SET_GLO(100,___G_u_23_vector_2d_ref,___PRM_vector_2d_ref)
   ___SET_GLO(101,___G_u_23_vector_2d_set_21_,___PRM_vector_2d_set_21_)
   ___SET_GLO(98,___G_u_23_vector,___PRM_vector)
   ___SET_GLO(75,___G_u_23_make_2d_vector,___PRM_make_2d_vector)
   ___SET_GLO(103,___G_u_23_void,___PRM_void)
   ___SET_GLO(4,___G_dynamic,___NUL)
   ___SET_R1(___VOID)
   ___ADJFP(-3)
   ___CHECK_HEAP(6,4096)
___DEF_SLBL(6,___L6_shim_23_)
   ___ADJFP(-1)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L8_shim_23_)
   ___SET_R1(___SUB(3))
   ___SET_R0(___LBL(3))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),150,___G_error)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_bound_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 9
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_bound_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_bound_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_bound_3f_)
   ___SET_R1(___GLOBALVARREF(___R1))
   ___SET_R1(___BOOLEAN(___UNBOUNDP(___R1)))
   ___SET_R1(___BOOLEAN(___FALSEP(___R1)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_user_2d_var
#undef ___PH_LBL0
#define ___PH_LBL0 11
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_user_2d_var)
___DEF_P_HLBL(___L1_user_2d_var)
___DEF_P_HLBL(___L2_user_2d_var)
___DEF_P_HLBL(___L3_user_2d_var)
___DEF_P_HLBL(___L4_user_2d_var)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_user_2d_var)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_user_2d_var)
   ___SET_STK(1,___R0)
   ___ADJFP(1)
   ___IF(___SYMBOL2STRINGP_NOTFALSEP(___R2,___R1))
   ___GOTO(___L5_user_2d_var)
   ___END_IF
   ___SET_R2(___FAL)
   ___GOTO(___L6_user_2d_var)
___DEF_SLBL(1,___L1_user_2d_var)
   ___SET_R2(___R1)
   ___ADJFP(-3)
___DEF_GLBL(___L5_user_2d_var)
   ___SET_R1(___SUB(4))
   ___SET_R0(___LBL(2))
   ___ADJFP(3)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_string_2d_append)
___DEF_SLBL(2,___L2_user_2d_var)
   ___SET_R0(___LBL(3))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_string_2d__3e_symbol)
___DEF_SLBL(3,___L3_user_2d_var)
   ___SET_R0(___STK(-3))
   ___POLL(4)
___DEF_SLBL(4,___L4_user_2d_var)
   ___ADJFP(-4)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_make_2d_global_2d_var)
___DEF_GLBL(___L6_user_2d_var)
   ___SET_R0(___LBL(1))
   ___ADJFP(3)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_symbol_2d__3e_string)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_trap
#undef ___PH_LBL0
#define ___PH_LBL0 17
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_trap)
___DEF_P_HLBL(___L1_trap)
___DEF_P_HLBL(___L2_trap)
___DEF_P_HLBL(___L3_trap)
___DEF_P_HLBL(___L4_trap)
___DEF_P_HLBL(___L5_trap)
___DEF_P_HLBL(___L6_trap)
___DEF_P_HLBL(___L7_trap)
___DEF_P_HLBL(___L8_trap)
___DEF_P_HLBL(___L9_trap)
___DEF_P_HLBL(___L10_trap)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_trap)
   ___IF_NARGS_EQ(3,___NOTHING)
   ___WRONG_NARGS(0,3,0,0)
___DEF_GLBL(___L_trap)
   ___SET_R4(___GLOBALVARREF(___GLO_trap_2d_var))
   ___IF(___NOT(___UNBOUNDP(___R4)))
   ___GOTO(___L11_trap)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___SET_R1(___GLO__23__23_stdout_2d_port)
   ___ADJFP(8)
   ___POLL(1)
___DEF_SLBL(1,___L1_trap)
   ___SET_R0(___LBL(2))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),114,___G__23__23_force_2d_output)
___DEF_SLBL(2,___L2_trap)
   ___BEGIN_ALLOC_LIST(4UL,___STK(-4))
   ___ADD_LIST_ELEM(1,___STK(-5))
   ___ADD_LIST_ELEM(2,___STK(-6))
   ___ADD_LIST_ELEM(3,___SYM_trap)
   ___END_ALLOC_LIST(4)
   ___SET_R1(___GET_LIST(4))
   ___SET_R2(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(4))
   ___ADJFP(-4)
   ___CHECK_HEAP(3,4096)
___DEF_SLBL(3,___L3_trap)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_write)
___DEF_SLBL(4,___L4_trap)
   ___SET_R1(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(5))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_newline1)
___DEF_SLBL(5,___L5_trap)
   ___SET_R1(___FIX(70L))
   ___SET_R0(___STK(-3))
   ___POLL(6)
___DEF_SLBL(6,___L6_trap)
   ___ADJFP(-4)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),113,___G__23__23_exit)
___DEF_GLBL(___L11_trap)
   ___SET_STK(1,___ALLOC_CLO(3UL))
   ___BEGIN_SETUP_CLO(3,___STK(1),9)
   ___ADD_CLO_ELEM(0,___R2)
   ___ADD_CLO_ELEM(1,___R3)
   ___ADD_CLO_ELEM(2,___R1)
   ___END_SETUP_CLO(3)
   ___SET_R2(___STK(1))
   ___SET_R1(___PRC(32))
   ___ADJFP(1)
   ___CHECK_HEAP(7,4096)
___DEF_SLBL(7,___L7_trap)
   ___POLL(8)
___DEF_SLBL(8,___L8_trap)
   ___ADJFP(-1)
   ___JUMPGLONOTSAFE(___SET_NARGS(2),186,___G_with_2d_exception_2d_handler)
___DEF_SLBL(9,___L9_trap)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(9,0,0,0)
   ___SET_R3(___CLO(___R4,2))
   ___SET_R2(___CLO(___R4,1))
   ___SET_R1(___CLO(___R4,3))
   ___SET_R4(___GLOBALVARREF(___GLO_trap_2d_var))
   ___POLL(10)
___DEF_SLBL(10,___L10_trap)
   ___JUMPGENNOTSAFE(___SET_NARGS(3),___R4)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_with_2d_traps
#undef ___PH_LBL0
#define ___PH_LBL0 29
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R1 ___D_R2 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R1 ___R_R2 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_with_2d_traps)
___DEF_P_HLBL(___L1_with_2d_traps)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_with_2d_traps)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_with_2d_traps)
   ___SET_R2(___R1)
   ___SET_R1(___PRC(32))
   ___POLL(1)
___DEF_SLBL(1,___L1_with_2d_traps)
   ___JUMPGLONOTSAFE(___SET_NARGS(2),186,___G_with_2d_exception_2d_handler)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_translate
#undef ___PH_LBL0
#define ___PH_LBL0 32
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_translate)
___DEF_P_HLBL(___L1_translate)
___DEF_P_HLBL(___L2_translate)
___DEF_P_HLBL(___L3_translate)
___DEF_P_HLBL(___L4_translate)
___DEF_P_HLBL(___L5_translate)
___DEF_P_HLBL(___L6_translate)
___DEF_P_HLBL(___L7_translate)
___DEF_P_HLBL(___L8_translate)
___DEF_P_HLBL(___L9_translate)
___DEF_P_HLBL(___L10_translate)
___DEF_P_HLBL(___L11_translate)
___DEF_P_HLBL(___L12_translate)
___DEF_P_HLBL(___L13_translate)
___DEF_P_HLBL(___L14_translate)
___DEF_P_HLBL(___L15_translate)
___DEF_P_HLBL(___L16_translate)
___DEF_P_HLBL(___L17_translate)
___DEF_P_HLBL(___L18_translate)
___DEF_P_HLBL(___L19_translate)
___DEF_P_HLBL(___L20_translate)
___DEF_P_HLBL(___L21_translate)
___DEF_P_HLBL(___L22_translate)
___DEF_P_HLBL(___L23_translate)
___DEF_P_HLBL(___L24_translate)
___DEF_P_HLBL(___L25_translate)
___DEF_P_HLBL(___L26_translate)
___DEF_P_HLBL(___L27_translate)
___DEF_P_HLBL(___L28_translate)
___DEF_P_HLBL(___L29_translate)
___DEF_P_HLBL(___L30_translate)
___DEF_P_HLBL(___L31_translate)
___DEF_P_HLBL(___L32_translate)
___DEF_P_HLBL(___L33_translate)
___DEF_P_HLBL(___L34_translate)
___DEF_P_HLBL(___L35_translate)
___DEF_P_HLBL(___L36_translate)
___DEF_P_HLBL(___L37_translate)
___DEF_P_HLBL(___L38_translate)
___DEF_P_HLBL(___L39_translate)
___DEF_P_HLBL(___L40_translate)
___DEF_P_HLBL(___L41_translate)
___DEF_P_HLBL(___L42_translate)
___DEF_P_HLBL(___L43_translate)
___DEF_P_HLBL(___L44_translate)
___DEF_P_HLBL(___L45_translate)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_translate)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_translate)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___ADJFP(8)
   ___POLL(1)
___DEF_SLBL(1,___L1_translate)
   ___SET_R0(___LBL(2))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),176,___G_type_2d_exception_3f_)
___DEF_SLBL(2,___L2_translate)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L56_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(3))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),175,___G_type_2d_exception_2d_procedure)
___DEF_SLBL(3,___L3_translate)
   ___SET_STK(-5,___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(4))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),174,___G_type_2d_exception_2d_arguments)
___DEF_SLBL(4,___L4_translate)
   ___SET_R2(___R1)
   ___SET_R0(___STK(-7))
   ___SET_R1(___STK(-5))
   ___ADJFP(-8)
   ___POLL(5)
___DEF_SLBL(5,___L5_translate)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___ADJFP(8)
   ___POLL(6)
___DEF_SLBL(6,___L6_translate)
   ___SET_R0(___LBL(7))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),123,___G__23__23_procedure_2d_name)
___DEF_SLBL(7,___L7_translate)
   ___IF(___NOT(___SYMBOLP(___R1)))
   ___GOTO(___L46_translate)
   ___END_IF
   ___IF(___PAIRP(___STK(-6)))
   ___GOTO(___L47_translate)
   ___END_IF
   ___GOTO(___L54_translate)
___DEF_GLBL(___L46_translate)
   ___SET_R1(___SYM_unknown)
   ___IF(___NOT(___PAIRP(___STK(-6))))
   ___GOTO(___L54_translate)
   ___END_IF
___DEF_GLBL(___L47_translate)
   ___SET_R2(___CAR(___STK(-6)))
   ___IF(___NOT(___PAIRP(___STK(-6))))
   ___GOTO(___L55_translate)
   ___END_IF
___DEF_GLBL(___L48_translate)
   ___SET_R3(___CDR(___STK(-6)))
   ___IF(___NOT(___PAIRP(___R3)))
   ___GOTO(___L55_translate)
   ___END_IF
   ___SET_R3(___CADR(___STK(-6)))
___DEF_GLBL(___L49_translate)
   ___SET_R4(___GLOBALVARREF(___GLO_trap_2d_var))
   ___IF(___UNBOUNDP(___R4))
   ___GOTO(___L52_translate)
   ___END_IF
   ___SET_STK(-6,___ALLOC_CLO(3UL))
   ___BEGIN_SETUP_CLO(3,___STK(-6),10)
   ___ADD_CLO_ELEM(0,___R2)
   ___ADD_CLO_ELEM(1,___R3)
   ___ADD_CLO_ELEM(2,___R1)
   ___END_SETUP_CLO(3)
   ___SET_R2(___STK(-6))
   ___SET_R1(___LBL(0))
   ___SET_R0(___STK(-7))
   ___ADJFP(-6)
   ___CHECK_HEAP(8,4096)
___DEF_SLBL(8,___L8_translate)
   ___POLL(9)
___DEF_SLBL(9,___L9_translate)
___DEF_GLBL(___L50_translate)
   ___ADJFP(-2)
   ___JUMPGLONOTSAFE(___SET_NARGS(2),186,___G_with_2d_exception_2d_handler)
___DEF_SLBL(10,___L10_translate)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(10,0,0,0)
   ___SET_R3(___CLO(___R4,2))
   ___SET_R2(___CLO(___R4,1))
   ___SET_R1(___CLO(___R4,3))
   ___SET_R4(___GLOBALVARREF(___GLO_trap_2d_var))
   ___POLL(11)
___DEF_SLBL(11,___L11_translate)
   ___GOTO(___L51_translate)
___DEF_SLBL(12,___L12_translate)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(12,0,0,0)
   ___SET_R2(___CLO(___R4,1))
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_unbound)
   ___SET_R4(___GLOBALVARREF(___GLO_trap_2d_var))
   ___POLL(13)
___DEF_SLBL(13,___L13_translate)
___DEF_GLBL(___L51_translate)
   ___JUMPGENNOTSAFE(___SET_NARGS(3),___R4)
___DEF_GLBL(___L52_translate)
   ___SET_STK(-6,___R1)
   ___SET_STK(-5,___R2)
   ___SET_STK(-4,___R3)
   ___SET_R1(___GLO__23__23_stdout_2d_port)
   ___SET_R0(___LBL(14))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),114,___G__23__23_force_2d_output)
___DEF_SLBL(14,___L14_translate)
   ___BEGIN_ALLOC_LIST(4UL,___STK(-4))
   ___ADD_LIST_ELEM(1,___STK(-5))
   ___ADD_LIST_ELEM(2,___STK(-6))
   ___ADD_LIST_ELEM(3,___SYM_trap)
   ___END_ALLOC_LIST(4)
   ___SET_R1(___GET_LIST(4))
   ___SET_R2(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(16))
   ___ADJFP(-4)
   ___CHECK_HEAP(15,4096)
___DEF_SLBL(15,___L15_translate)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_write)
___DEF_SLBL(16,___L16_translate)
   ___SET_R1(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(17))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_newline1)
___DEF_SLBL(17,___L17_translate)
   ___SET_R1(___FIX(70L))
   ___SET_R0(___STK(-3))
   ___POLL(18)
___DEF_SLBL(18,___L18_translate)
   ___GOTO(___L53_translate)
___DEF_SLBL(19,___L19_translate)
   ___SET_R1(___FIX(71L))
   ___SET_R0(___STK(-3))
   ___POLL(20)
___DEF_SLBL(20,___L20_translate)
___DEF_GLBL(___L53_translate)
   ___ADJFP(-4)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),113,___G__23__23_exit)
___DEF_GLBL(___L54_translate)
   ___SET_R2(___FAL)
   ___IF(___PAIRP(___STK(-6)))
   ___GOTO(___L48_translate)
   ___END_IF
___DEF_GLBL(___L55_translate)
   ___SET_R3(___FAL)
   ___GOTO(___L49_translate)
___DEF_GLBL(___L56_translate)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(21))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),164,___G_range_2d_exception_3f_)
___DEF_SLBL(21,___L21_translate)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L57_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(22))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),163,___G_range_2d_exception_2d_procedure)
___DEF_SLBL(22,___L22_translate)
   ___SET_STK(-5,___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(4))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),162,___G_range_2d_exception_2d_arguments)
___DEF_GLBL(___L57_translate)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(23))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),148,___G_divide_2d_by_2d_zero_2d_exception_3f_)
___DEF_SLBL(23,___L23_translate)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L58_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(24))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),147,___G_divide_2d_by_2d_zero_2d_exception_2d_procedure)
___DEF_SLBL(24,___L24_translate)
   ___SET_STK(-5,___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(4))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),146,___G_divide_2d_by_2d_zero_2d_exception_2d_arguments)
___DEF_GLBL(___L58_translate)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(25))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),178,___G_unbound_2d_global_2d_exception_3f_)
___DEF_SLBL(25,___L25_translate)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L62_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(26))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),156,___G_nonprocedure_2d_operator_2d_exception_3f_)
___DEF_SLBL(26,___L26_translate)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L60_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(27))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),155,___G_nonprocedure_2d_operator_2d_exception_2d_operator)
___DEF_SLBL(27,___L27_translate)
   ___SET_STK(-5,___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(28))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),154,___G_nonprocedure_2d_operator_2d_exception_2d_arguments)
___DEF_SLBL(28,___L28_translate)
   ___SET_R0(___LBL(29))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_length)
___DEF_SLBL(29,___L29_translate)
   ___SET_R3(___R1)
   ___SET_R1(___SYM_call)
   ___SET_R0(___STK(-7))
   ___SET_R2(___STK(-5))
   ___POLL(30)
___DEF_SLBL(30,___L30_translate)
   ___GOTO(___L59_translate)
___DEF_SLBL(31,___L31_translate)
   ___SET_R3(___R1)
   ___SET_R1(___SYM_arity)
   ___SET_R0(___STK(-7))
   ___SET_R2(___STK(-5))
   ___POLL(32)
___DEF_SLBL(32,___L32_translate)
___DEF_GLBL(___L59_translate)
   ___ADJFP(-8)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L60_translate)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(33))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),190,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_3f_)
___DEF_SLBL(33,___L33_translate)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L61_translate)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(34))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),189,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_procedure)
___DEF_SLBL(34,___L34_translate)
   ___SET_STK(-5,___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(35))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),188,___G_wrong_2d_number_2d_of_2d_arguments_2d_exception_2d_arguments)
___DEF_SLBL(35,___L35_translate)
   ___SET_R0(___LBL(31))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_length)
___DEF_GLBL(___L61_translate)
   ___SET_R1(___STK(-6))
   ___SET_R2(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(19))
   ___ADJFP(-4)
   ___JUMPGLONOTSAFE(___SET_NARGS(2),145,___G_display_2d_exception)
___DEF_GLBL(___L62_translate)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(36))
   ___ADJFP(-4)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),177,___G_unbound_2d_global_2d_exception_2d_variable)
___DEF_SLBL(36,___L36_translate)
   ___IF(___SYMBOL2STRINGP_NOTFALSEP(___R2,___R1))
   ___GOTO(___L63_translate)
   ___END_IF
   ___SET_R2(___FAL)
   ___GOTO(___L67_translate)
___DEF_SLBL(37,___L37_translate)
   ___SET_R2(___R1)
___DEF_GLBL(___L63_translate)
   ___SET_R1(___STRINGLENGTH(___R2))
   ___IF(___NOT(___FIXGT(___R1,___FIX(2L))))
   ___GOTO(___L64_translate)
   ___END_IF
   ___SET_STK(-2,___R2)
   ___SET_R1(___R2)
   ___SET_R3(___FIX(2L))
   ___SET_R2(___FIX(0L))
   ___SET_R0(___LBL(38))
   ___ADJFP(4)
   ___JUMPPRM(___SET_NARGS(3),___PRM__23__23_substring)
___DEF_SLBL(38,___L38_translate)
   ___SET_R2(___SUB(5))
   ___SET_R0(___LBL(39))
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_string_3d__3f_)
___DEF_SLBL(39,___L39_translate)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L66_translate)
   ___END_IF
   ___SET_R2(___STK(-6))
   ___ADJFP(-4)
___DEF_GLBL(___L64_translate)
   ___SET_R1(___R2)
   ___SET_R0(___LBL(40))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_string_2d__3e_symbol)
___DEF_SLBL(40,___L40_translate)
   ___SET_R2(___GLOBALVARREF(___GLO_trap_2d_var))
   ___IF(___UNBOUNDP(___R2))
   ___GOTO(___L65_translate)
   ___END_IF
   ___SET_STK(-2,___ALLOC_CLO(1UL))
   ___BEGIN_SETUP_CLO(1,___STK(-2),12)
   ___ADD_CLO_ELEM(0,___R1)
   ___END_SETUP_CLO(1)
   ___SET_R2(___STK(-2))
   ___SET_R1(___LBL(0))
   ___SET_R0(___STK(-3))
   ___ADJFP(-2)
   ___CHECK_HEAP(41,4096)
___DEF_SLBL(41,___L41_translate)
   ___POLL(42)
___DEF_SLBL(42,___L42_translate)
   ___GOTO(___L50_translate)
___DEF_GLBL(___L65_translate)
   ___SET_STK(-2,___R1)
   ___SET_R1(___GLO__23__23_stdout_2d_port)
   ___SET_R0(___LBL(43))
   ___ADJFP(4)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),114,___G__23__23_force_2d_output)
___DEF_SLBL(43,___L43_translate)
   ___BEGIN_ALLOC_LIST(4UL,___FAL)
   ___ADD_LIST_ELEM(1,___STK(-6))
   ___ADD_LIST_ELEM(2,___SYM_unbound)
   ___ADD_LIST_ELEM(3,___SYM_trap)
   ___END_ALLOC_LIST(4)
   ___SET_R1(___GET_LIST(4))
   ___SET_R2(___GLO__23__23_stderr_2d_port)
   ___SET_R0(___LBL(16))
   ___ADJFP(-4)
   ___CHECK_HEAP(44,4096)
___DEF_SLBL(44,___L44_translate)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_write)
___DEF_GLBL(___L66_translate)
   ___SET_R3(___STRINGLENGTH(___STK(-6)))
   ___SET_R1(___STK(-6))
   ___SET_R2(___FIX(2L))
   ___SET_R0(___LBL(45))
   ___ADJFP(-4)
   ___JUMPPRM(___SET_NARGS(3),___PRM__23__23_substring)
___DEF_SLBL(45,___L45_translate)
   ___SET_R0(___LBL(40))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_string_2d__3e_symbol)
___DEF_GLBL(___L67_translate)
   ___SET_R0(___LBL(37))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_symbol_2d__3e_string)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_fix_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 79
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_fix_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_fix_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_fix_3f_)
   ___SET_R1(___BOOLEAN(___FIXNUMP(___R1)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H__2d__3e_fl
#undef ___PH_LBL0
#define ___PH_LBL0 81
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_R0 ___D_R1 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0__2d__3e_fl)
___DEF_P_HLBL(___L1__2d__3e_fl)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0__2d__3e_fl)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L__2d__3e_fl)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L2__2d__3e_fl)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(1,4096)
___DEF_SLBL(1,___L1__2d__3e_fl)
   ___JUMPRET(___R0)
___DEF_GLBL(___L2__2d__3e_fl)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_num_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 84
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_num_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_num_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_num_3f_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L1_num_3f_)
   ___END_IF
   ___SET_R1(___TRU)
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_num_3f_)
   ___SET_R1(___BOOLEAN(___FLONUMP(___R1)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_op_2b_
#undef ___PH_LBL0
#define ___PH_LBL0 86
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \
 ___D_F64(___F64V3)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_op_2b_)
___DEF_P_HLBL(___L1_op_2b_)
___DEF_P_HLBL(___L2_op_2b_)
___DEF_P_HLBL(___L3_op_2b_)
___DEF_P_HLBL(___L4_op_2b_)
___DEF_P_HLBL(___L5_op_2b_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_op_2b_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_op_2b_)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L7_op_2b_)
   ___END_IF
   ___SET_R3(___FIXADDP(___R1,___R2))
   ___SET_STK(1,___R1)
   ___SET_R1(___R3)
   ___ADJFP(1)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L6_op_2b_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___STK(0))
   ___SET_R1(___SYM_overflow)
   ___POLL(1)
___DEF_SLBL(1,___L1_op_2b_)
   ___ADJFP(-1)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L6_op_2b_)
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_GLBL(___L7_op_2b_)
   ___IF(___FIXNUMP(___R1))
   ___GOTO(___L8_op_2b_)
   ___END_IF
   ___IF(___NOT(___FLONUMP(___R1)))
   ___GOTO(___L14_op_2b_)
   ___END_IF
___DEF_GLBL(___L8_op_2b_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L13_op_2b_)
   ___END_IF
___DEF_GLBL(___L9_op_2b_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L12_op_2b_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_op_2b_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L11_op_2b_)
   ___END_IF
___DEF_GLBL(___L10_op_2b_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_op_2b_)
___DEF_GLBL(___L11_op_2b_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_F64(___F64V3,___F64ADD(___F64V1,___F64V2))
   ___SET_R1(___F64BOX(___F64V3))
   ___CHECK_HEAP_FLO(4,4096)
___DEF_SLBL(4,___L4_op_2b_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L12_op_2b_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L10_op_2b_)
   ___END_IF
   ___GOTO(___L11_op_2b_)
___DEF_GLBL(___L13_op_2b_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L9_op_2b_)
   ___END_IF
___DEF_GLBL(___L14_op_2b_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__2b_)
   ___POLL(5)
___DEF_SLBL(5,___L5_op_2b_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__2b_
#undef ___PH_LBL0
#define ___PH_LBL0 93
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__2b_)
___DEF_P_HLBL(___L1_u_23__2b_)
___DEF_P_HLBL(___L2_u_23__2b_)
___DEF_P_HLBL(___L3_u_23__2b_)
___DEF_P_HLBL(___L4_u_23__2b_)
___DEF_P_HLBL(___L5_u_23__2b_)
___DEF_P_HLBL(___L6_u_23__2b_)
___DEF_P_HLBL(___L7_u_23__2b_)
___DEF_P_HLBL(___L8_u_23__2b_)
___DEF_P_HLBL(___L9_u_23__2b_)
___DEF_P_HLBL(___L10_u_23__2b_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__2b_)
   ___IF_NARGS_EQ(0,___SET_R1(___FIX(0L)) ___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,0,2,0)
___DEF_GLBL(___L_u_23__2b_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L11_u_23__2b_)
   ___END_IF
   ___SET_R2(___GLO_absent)
   ___IF(___EQP(___R2,___GLO_absent))
   ___GOTO(___L12_u_23__2b_)
   ___END_IF
   ___GOTO(___L14_u_23__2b_)
___DEF_GLBL(___L11_u_23__2b_)
   ___IF(___NOT(___EQP(___R2,___GLO_absent)))
   ___GOTO(___L14_u_23__2b_)
   ___END_IF
___DEF_GLBL(___L12_u_23__2b_)
   ___SET_R2(___FIX(0L))
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__2b_)
___DEF_GLBL(___L13_u_23__2b_)
   ___JUMPINT(___SET_NARGS(2),___PRC(86),___L_op_2b_)
___DEF_GLBL(___L14_u_23__2b_)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L15_u_23__2b_)
   ___END_IF
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23__2b_)
   ___GOTO(___L13_u_23__2b_)
___DEF_GLBL(___L15_u_23__2b_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___ADJFP(8)
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23__2b_)
   ___SET_R0(___LBL(4))
   ___JUMPINT(___SET_NARGS(2),___PRC(86),___L_op_2b_)
___DEF_SLBL(4,___L4_u_23__2b_)
   ___SET_R2(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(5)
___DEF_SLBL(5,___L5_u_23__2b_)
   ___GOTO(___L16_u_23__2b_)
___DEF_SLBL(6,___L6_u_23__2b_)
   ___SET_R2(___CDR(___STK(-6)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__2b_)
___DEF_GLBL(___L16_u_23__2b_)
   ___IF(___NULLP(___R2))
   ___GOTO(___L18_u_23__2b_)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_R2(___CAR(___R2))
   ___ADJFP(8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__2b_)
   ___SET_R0(___LBL(9))
   ___JUMPINT(___SET_NARGS(2),___PRC(86),___L_op_2b_)
___DEF_SLBL(9,___L9_u_23__2b_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L17_u_23__2b_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(10))
   ___JUMPINT(___SET_NARGS(2),___PRC(86),___L_op_2b_)
___DEF_SLBL(10,___L10_u_23__2b_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L17_u_23__2b_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(6))
   ___JUMPINT(___SET_NARGS(2),___PRC(86),___L_op_2b_)
___DEF_GLBL(___L17_u_23__2b_)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L18_u_23__2b_)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_op_2d_
#undef ___PH_LBL0
#define ___PH_LBL0 105
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \
 ___D_F64(___F64V3)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_op_2d_)
___DEF_P_HLBL(___L1_op_2d_)
___DEF_P_HLBL(___L2_op_2d_)
___DEF_P_HLBL(___L3_op_2d_)
___DEF_P_HLBL(___L4_op_2d_)
___DEF_P_HLBL(___L5_op_2d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_op_2d_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_op_2d_)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L7_op_2d_)
   ___END_IF
   ___SET_R3(___FIXSUBP(___R1,___R2))
   ___SET_STK(1,___R1)
   ___SET_R1(___R3)
   ___ADJFP(1)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L6_op_2d_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___STK(0))
   ___SET_R1(___SYM_overflow)
   ___POLL(1)
___DEF_SLBL(1,___L1_op_2d_)
   ___ADJFP(-1)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L6_op_2d_)
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_GLBL(___L7_op_2d_)
   ___IF(___FIXNUMP(___R1))
   ___GOTO(___L8_op_2d_)
   ___END_IF
   ___IF(___NOT(___FLONUMP(___R1)))
   ___GOTO(___L14_op_2d_)
   ___END_IF
___DEF_GLBL(___L8_op_2d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L13_op_2d_)
   ___END_IF
___DEF_GLBL(___L9_op_2d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L12_op_2d_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_op_2d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L11_op_2d_)
   ___END_IF
___DEF_GLBL(___L10_op_2d_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_op_2d_)
___DEF_GLBL(___L11_op_2d_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_F64(___F64V3,___F64SUB(___F64V1,___F64V2))
   ___SET_R1(___F64BOX(___F64V3))
   ___CHECK_HEAP_FLO(4,4096)
___DEF_SLBL(4,___L4_op_2d_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L12_op_2d_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L10_op_2d_)
   ___END_IF
   ___GOTO(___L11_op_2d_)
___DEF_GLBL(___L13_op_2d_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L9_op_2d_)
   ___END_IF
___DEF_GLBL(___L14_op_2d_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__2d_)
   ___POLL(5)
___DEF_SLBL(5,___L5_op_2d_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__2d_
#undef ___PH_LBL0
#define ___PH_LBL0 112
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__2d_)
___DEF_P_HLBL(___L1_u_23__2d_)
___DEF_P_HLBL(___L2_u_23__2d_)
___DEF_P_HLBL(___L3_u_23__2d_)
___DEF_P_HLBL(___L4_u_23__2d_)
___DEF_P_HLBL(___L5_u_23__2d_)
___DEF_P_HLBL(___L6_u_23__2d_)
___DEF_P_HLBL(___L7_u_23__2d_)
___DEF_P_HLBL(___L8_u_23__2d_)
___DEF_P_HLBL(___L9_u_23__2d_)
___DEF_P_HLBL(___L10_u_23__2d_)
___DEF_P_HLBL(___L11_u_23__2d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__2d_)
   ___IF_NARGS_EQ(0,___SET_R1(___FIX(0L)) ___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,0,2,0)
___DEF_GLBL(___L_u_23__2d_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L12_u_23__2d_)
   ___END_IF
   ___SET_R2(___GLO_absent)
   ___IF(___EQP(___R2,___GLO_absent))
   ___GOTO(___L13_u_23__2d_)
   ___END_IF
   ___GOTO(___L16_u_23__2d_)
___DEF_GLBL(___L12_u_23__2d_)
   ___IF(___NOT(___EQP(___R2,___GLO_absent)))
   ___GOTO(___L16_u_23__2d_)
   ___END_IF
___DEF_GLBL(___L13_u_23__2d_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L15_u_23__2d_)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R1(___FIX(0L))
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__2d_)
___DEF_GLBL(___L14_u_23__2d_)
   ___JUMPINT(___SET_NARGS(2),___PRC(105),___L_op_2d_)
___DEF_GLBL(___L15_u_23__2d_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64NEG(___F64V1))
   ___SET_R1(___F64BOX(___F64V2))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__2d_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L16_u_23__2d_)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L17_u_23__2d_)
   ___END_IF
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23__2d_)
   ___GOTO(___L14_u_23__2d_)
___DEF_GLBL(___L17_u_23__2d_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___ADJFP(8)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__2d_)
   ___SET_R0(___LBL(5))
   ___JUMPINT(___SET_NARGS(2),___PRC(105),___L_op_2d_)
___DEF_SLBL(5,___L5_u_23__2d_)
   ___SET_R2(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23__2d_)
   ___GOTO(___L18_u_23__2d_)
___DEF_SLBL(7,___L7_u_23__2d_)
   ___SET_R2(___CDR(___STK(-6)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__2d_)
___DEF_GLBL(___L18_u_23__2d_)
   ___IF(___NULLP(___R2))
   ___GOTO(___L20_u_23__2d_)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_R2(___CAR(___R2))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__2d_)
   ___SET_R0(___LBL(10))
   ___JUMPINT(___SET_NARGS(2),___PRC(105),___L_op_2d_)
___DEF_SLBL(10,___L10_u_23__2d_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L19_u_23__2d_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(11))
   ___JUMPINT(___SET_NARGS(2),___PRC(105),___L_op_2d_)
___DEF_SLBL(11,___L11_u_23__2d_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L19_u_23__2d_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(7))
   ___JUMPINT(___SET_NARGS(2),___PRC(105),___L_op_2d_)
___DEF_GLBL(___L19_u_23__2d_)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L20_u_23__2d_)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_op_2a_
#undef ___PH_LBL0
#define ___PH_LBL0 125
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \
 ___D_F64(___F64V3)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_op_2a_)
___DEF_P_HLBL(___L1_op_2a_)
___DEF_P_HLBL(___L2_op_2a_)
___DEF_P_HLBL(___L3_op_2a_)
___DEF_P_HLBL(___L4_op_2a_)
___DEF_P_HLBL(___L5_op_2a_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_op_2a_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_op_2a_)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L7_op_2a_)
   ___END_IF
   ___SET_R3(___FIXMULP(___R1,___R2))
   ___SET_STK(1,___R1)
   ___SET_R1(___R3)
   ___ADJFP(1)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L6_op_2a_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___STK(0))
   ___SET_R1(___SYM_overflow)
   ___POLL(1)
___DEF_SLBL(1,___L1_op_2a_)
   ___ADJFP(-1)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L6_op_2a_)
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_GLBL(___L7_op_2a_)
   ___IF(___FIXNUMP(___R1))
   ___GOTO(___L8_op_2a_)
   ___END_IF
   ___IF(___NOT(___FLONUMP(___R1)))
   ___GOTO(___L14_op_2a_)
   ___END_IF
___DEF_GLBL(___L8_op_2a_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L13_op_2a_)
   ___END_IF
___DEF_GLBL(___L9_op_2a_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L12_op_2a_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_op_2a_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L11_op_2a_)
   ___END_IF
___DEF_GLBL(___L10_op_2a_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_op_2a_)
___DEF_GLBL(___L11_op_2a_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_F64(___F64V3,___F64MUL(___F64V1,___F64V2))
   ___SET_R1(___F64BOX(___F64V3))
   ___CHECK_HEAP_FLO(4,4096)
___DEF_SLBL(4,___L4_op_2a_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L12_op_2a_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L10_op_2a_)
   ___END_IF
   ___GOTO(___L11_op_2a_)
___DEF_GLBL(___L13_op_2a_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L9_op_2a_)
   ___END_IF
___DEF_GLBL(___L14_op_2a_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__2a_)
   ___POLL(5)
___DEF_SLBL(5,___L5_op_2a_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__2a_
#undef ___PH_LBL0
#define ___PH_LBL0 132
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__2a_)
___DEF_P_HLBL(___L1_u_23__2a_)
___DEF_P_HLBL(___L2_u_23__2a_)
___DEF_P_HLBL(___L3_u_23__2a_)
___DEF_P_HLBL(___L4_u_23__2a_)
___DEF_P_HLBL(___L5_u_23__2a_)
___DEF_P_HLBL(___L6_u_23__2a_)
___DEF_P_HLBL(___L7_u_23__2a_)
___DEF_P_HLBL(___L8_u_23__2a_)
___DEF_P_HLBL(___L9_u_23__2a_)
___DEF_P_HLBL(___L10_u_23__2a_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__2a_)
   ___IF_NARGS_EQ(0,___SET_R1(___FIX(1L)) ___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,0,2,0)
___DEF_GLBL(___L_u_23__2a_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L11_u_23__2a_)
   ___END_IF
   ___SET_R2(___GLO_absent)
   ___IF(___EQP(___R2,___GLO_absent))
   ___GOTO(___L12_u_23__2a_)
   ___END_IF
   ___GOTO(___L14_u_23__2a_)
___DEF_GLBL(___L11_u_23__2a_)
   ___IF(___NOT(___EQP(___R2,___GLO_absent)))
   ___GOTO(___L14_u_23__2a_)
   ___END_IF
___DEF_GLBL(___L12_u_23__2a_)
   ___SET_R2(___FIX(1L))
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__2a_)
___DEF_GLBL(___L13_u_23__2a_)
   ___JUMPINT(___SET_NARGS(2),___PRC(125),___L_op_2a_)
___DEF_GLBL(___L14_u_23__2a_)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L15_u_23__2a_)
   ___END_IF
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23__2a_)
   ___GOTO(___L13_u_23__2a_)
___DEF_GLBL(___L15_u_23__2a_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___ADJFP(8)
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23__2a_)
   ___SET_R0(___LBL(4))
   ___JUMPINT(___SET_NARGS(2),___PRC(125),___L_op_2a_)
___DEF_SLBL(4,___L4_u_23__2a_)
   ___SET_R2(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(5)
___DEF_SLBL(5,___L5_u_23__2a_)
   ___GOTO(___L16_u_23__2a_)
___DEF_SLBL(6,___L6_u_23__2a_)
   ___SET_R2(___CDR(___STK(-6)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__2a_)
___DEF_GLBL(___L16_u_23__2a_)
   ___IF(___NULLP(___R2))
   ___GOTO(___L18_u_23__2a_)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_R2(___CAR(___R2))
   ___ADJFP(8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__2a_)
   ___SET_R0(___LBL(9))
   ___JUMPINT(___SET_NARGS(2),___PRC(125),___L_op_2a_)
___DEF_SLBL(9,___L9_u_23__2a_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L17_u_23__2a_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(10))
   ___JUMPINT(___SET_NARGS(2),___PRC(125),___L_op_2a_)
___DEF_SLBL(10,___L10_u_23__2a_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L17_u_23__2a_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(6))
   ___JUMPINT(___SET_NARGS(2),___PRC(125),___L_op_2a_)
___DEF_GLBL(___L17_u_23__2a_)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L18_u_23__2a_)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_fxdiv
#undef ___PH_LBL0
#define ___PH_LBL0 144
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_fxdiv)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_fxdiv)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_fxdiv)
   ___IF(___NOT(___EQP(___R2,___FIX(-1L))))
   ___GOTO(___L1_fxdiv)
   ___END_IF
   ___SET_R1(___FIXNEGP(___R1))
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_fxdiv)
   ___SET_R1(___FIXQUO(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__2f_
#undef ___PH_LBL0
#define ___PH_LBL0 146
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \
 ___D_F64(___F64V3)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__2f_)
___DEF_P_HLBL(___L1_u_23__2f_)
___DEF_P_HLBL(___L2_u_23__2f_)
___DEF_P_HLBL(___L3_u_23__2f_)
___DEF_P_HLBL(___L4_u_23__2f_)
___DEF_P_HLBL(___L5_u_23__2f_)
___DEF_P_HLBL(___L6_u_23__2f_)
___DEF_P_HLBL(___L7_u_23__2f_)
___DEF_P_HLBL(___L8_u_23__2f_)
___DEF_P_HLBL(___L9_u_23__2f_)
___DEF_P_HLBL(___L10_u_23__2f_)
___DEF_P_HLBL(___L11_u_23__2f_)
___DEF_P_HLBL(___L12_u_23__2f_)
___DEF_P_HLBL(___L13_u_23__2f_)
___DEF_P_HLBL(___L14_u_23__2f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__2f_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__2f_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L15_u_23__2f_)
   ___END_IF
   ___SET_R2(___GLO_absent)
   ___IF(___EQP(___R2,___GLO_absent))
   ___GOTO(___L16_u_23__2f_)
   ___END_IF
   ___GOTO(___L34_u_23__2f_)
___DEF_GLBL(___L15_u_23__2f_)
   ___IF(___NOT(___EQP(___R2,___GLO_absent)))
   ___GOTO(___L34_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L16_u_23__2f_)
   ___SET_R2(___R1)
   ___SET_R1(___FIX(1L))
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__2f_)
___DEF_GLBL(___L17_u_23__2f_)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L24_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L18_u_23__2f_)
   ___IF(___NOT(___EQP(___R2,___FIX(0L))))
   ___GOTO(___L20_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L19_u_23__2f_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__2f_)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23__2f_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L20_u_23__2f_)
   ___SET_R3(___FIXREM(___R1,___R2))
   ___IF(___NOT(___EQP(___FIX(0L),___R3)))
   ___GOTO(___L26_u_23__2f_)
   ___END_IF
   ___IF(___NOT(___EQP(___R2,___FIX(-1L))))
   ___GOTO(___L21_u_23__2f_)
   ___END_IF
   ___SET_R3(___FIXNEGP(___R1))
   ___GOTO(___L22_u_23__2f_)
___DEF_GLBL(___L21_u_23__2f_)
   ___SET_R3(___FIXQUO(___R1,___R2))
___DEF_GLBL(___L22_u_23__2f_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R3)
   ___ADJFP(1)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L23_u_23__2f_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___STK(0))
   ___SET_R1(___SYM_overflow)
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23__2f_)
   ___ADJFP(-1)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L23_u_23__2f_)
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_SLBL(4,___L4_u_23__2f_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NULLP(___R2))
   ___GOTO(___L30_u_23__2f_)
   ___END_IF
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(9))
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L18_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L24_u_23__2f_)
   ___IF(___FIXNUMP(___R1))
   ___GOTO(___L25_u_23__2f_)
   ___END_IF
   ___IF(___NOT(___FLONUMP(___R1)))
   ___GOTO(___L19_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L25_u_23__2f_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L26_u_23__2f_)
   ___END_IF
   ___IF(___NOT(___FLONUMP(___R2)))
   ___GOTO(___L19_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L26_u_23__2f_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L29_u_23__2f_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(5,4096)
___DEF_SLBL(5,___L5_u_23__2f_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L28_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L27_u_23__2f_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(6,4096)
___DEF_SLBL(6,___L6_u_23__2f_)
___DEF_GLBL(___L28_u_23__2f_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_F64(___F64V3,___F64DIV(___F64V1,___F64V2))
   ___SET_R1(___F64BOX(___F64V3))
   ___CHECK_HEAP_FLO(7,4096)
___DEF_SLBL(7,___L7_u_23__2f_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L29_u_23__2f_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L27_u_23__2f_)
   ___END_IF
   ___GOTO(___L28_u_23__2f_)
___DEF_SLBL(8,___L8_u_23__2f_)
   ___SET_R2(___CDR(___STK(-6)))
   ___IF(___NOT(___NULLP(___R2)))
   ___GOTO(___L31_u_23__2f_)
   ___END_IF
___DEF_GLBL(___L30_u_23__2f_)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L31_u_23__2f_)
   ___SET_STK(-6,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(4))
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L18_u_23__2f_)
   ___END_IF
   ___GOTO(___L24_u_23__2f_)
___DEF_SLBL(9,___L9_u_23__2f_)
   ___SET_R2(___CDR(___STK(-6)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(10)
___DEF_SLBL(10,___L10_u_23__2f_)
   ___GOTO(___L32_u_23__2f_)
___DEF_SLBL(11,___L11_u_23__2f_)
   ___SET_R2(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(12)
___DEF_SLBL(12,___L12_u_23__2f_)
___DEF_GLBL(___L32_u_23__2f_)
   ___IF(___NULLP(___R2))
   ___GOTO(___L33_u_23__2f_)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_R2(___CAR(___R2))
   ___SET_R0(___LBL(8))
   ___ADJFP(8)
   ___POLL(13)
___DEF_SLBL(13,___L13_u_23__2f_)
   ___GOTO(___L17_u_23__2f_)
___DEF_GLBL(___L33_u_23__2f_)
   ___JUMPRET(___R0)
___DEF_GLBL(___L34_u_23__2f_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___SET_R0(___LBL(11))
   ___ADJFP(8)
   ___POLL(14)
___DEF_SLBL(14,___L14_u_23__2f_)
   ___GOTO(___L17_u_23__2f_)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__3d_
#undef ___PH_LBL0
#define ___PH_LBL0 162
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__3d_)
___DEF_P_HLBL(___L1_u_23__3d_)
___DEF_P_HLBL(___L2_u_23__3d_)
___DEF_P_HLBL(___L3_u_23__3d_)
___DEF_P_HLBL(___L4_u_23__3d_)
___DEF_P_HLBL(___L5_u_23__3d_)
___DEF_P_HLBL(___L6_u_23__3d_)
___DEF_P_HLBL(___L7_u_23__3d_)
___DEF_P_HLBL(___L8_u_23__3d_)
___DEF_P_HLBL(___L9_u_23__3d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__3d_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__3d_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L10_u_23__3d_)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___IF(___NULLP(___R3))
   ___GOTO(___L11_u_23__3d_)
   ___END_IF
   ___GOTO(___L25_u_23__3d_)
___DEF_GLBL(___L10_u_23__3d_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L25_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L11_u_23__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__3d_)
___DEF_GLBL(___L12_u_23__3d_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L22_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L13_u_23__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L20_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L14_u_23__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L19_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L15_u_23__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L18_u_23__3d_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L17_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L16_u_23__3d_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_u_23__3d_)
___DEF_GLBL(___L17_u_23__3d_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_R1(___BOOLEAN(___F64EQ(___F64V1,___F64V2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L18_u_23__3d_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L16_u_23__3d_)
   ___END_IF
   ___GOTO(___L17_u_23__3d_)
___DEF_GLBL(___L19_u_23__3d_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L15_u_23__3d_)
   ___END_IF
   ___GOTO(___L21_u_23__3d_)
___DEF_GLBL(___L20_u_23__3d_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L14_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L21_u_23__3d_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__3d_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__3d_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(5,___L5_u_23__3d_)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L23_u_23__3d_)
   ___END_IF
   ___IF(___NULLP(___STK(-5)))
   ___GOTO(___L27_u_23__3d_)
   ___END_IF
   ___SET_R1(___CAR(___STK(-5)))
   ___SET_R2(___CDR(___STK(-5)))
   ___SET_STK(-5,___R1)
   ___SET_STK(-4,___R2)
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(6))
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L13_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L22_u_23__3d_)
   ___SET_R1(___BOOLEAN(___FIXEQ(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_SLBL(6,___L6_u_23__3d_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L24_u_23__3d_)
   ___END_IF
___DEF_GLBL(___L23_u_23__3d_)
   ___SET_R1(___FAL)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L24_u_23__3d_)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L27_u_23__3d_)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__3d_)
   ___GOTO(___L26_u_23__3d_)
___DEF_GLBL(___L25_u_23__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__3d_)
___DEF_GLBL(___L26_u_23__3d_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_STK(3,___R3)
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__3d_)
   ___GOTO(___L12_u_23__3d_)
___DEF_GLBL(___L27_u_23__3d_)
   ___SET_R1(___TRU)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__3c_
#undef ___PH_LBL0
#define ___PH_LBL0 173
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__3c_)
___DEF_P_HLBL(___L1_u_23__3c_)
___DEF_P_HLBL(___L2_u_23__3c_)
___DEF_P_HLBL(___L3_u_23__3c_)
___DEF_P_HLBL(___L4_u_23__3c_)
___DEF_P_HLBL(___L5_u_23__3c_)
___DEF_P_HLBL(___L6_u_23__3c_)
___DEF_P_HLBL(___L7_u_23__3c_)
___DEF_P_HLBL(___L8_u_23__3c_)
___DEF_P_HLBL(___L9_u_23__3c_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__3c_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__3c_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L10_u_23__3c_)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___IF(___NULLP(___R3))
   ___GOTO(___L11_u_23__3c_)
   ___END_IF
   ___GOTO(___L25_u_23__3c_)
___DEF_GLBL(___L10_u_23__3c_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L25_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L11_u_23__3c_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__3c_)
___DEF_GLBL(___L12_u_23__3c_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L22_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L13_u_23__3c_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L20_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L14_u_23__3c_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L19_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L15_u_23__3c_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L18_u_23__3c_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__3c_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L17_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L16_u_23__3c_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_u_23__3c_)
___DEF_GLBL(___L17_u_23__3c_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_R1(___BOOLEAN(___F64LT(___F64V1,___F64V2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L18_u_23__3c_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L16_u_23__3c_)
   ___END_IF
   ___GOTO(___L17_u_23__3c_)
___DEF_GLBL(___L19_u_23__3c_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L15_u_23__3c_)
   ___END_IF
   ___GOTO(___L21_u_23__3c_)
___DEF_GLBL(___L20_u_23__3c_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L14_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L21_u_23__3c_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__3c_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__3c_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(5,___L5_u_23__3c_)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L23_u_23__3c_)
   ___END_IF
   ___IF(___NULLP(___STK(-5)))
   ___GOTO(___L27_u_23__3c_)
   ___END_IF
   ___SET_R1(___CAR(___STK(-5)))
   ___SET_R2(___CDR(___STK(-5)))
   ___SET_STK(-5,___R1)
   ___SET_STK(-4,___R2)
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(6))
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L13_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L22_u_23__3c_)
   ___SET_R1(___BOOLEAN(___FIXLT(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_SLBL(6,___L6_u_23__3c_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L24_u_23__3c_)
   ___END_IF
___DEF_GLBL(___L23_u_23__3c_)
   ___SET_R1(___FAL)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L24_u_23__3c_)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L27_u_23__3c_)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__3c_)
   ___GOTO(___L26_u_23__3c_)
___DEF_GLBL(___L25_u_23__3c_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__3c_)
___DEF_GLBL(___L26_u_23__3c_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_STK(3,___R3)
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__3c_)
   ___GOTO(___L12_u_23__3c_)
___DEF_GLBL(___L27_u_23__3c_)
   ___SET_R1(___TRU)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__3e_
#undef ___PH_LBL0
#define ___PH_LBL0 184
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__3e_)
___DEF_P_HLBL(___L1_u_23__3e_)
___DEF_P_HLBL(___L2_u_23__3e_)
___DEF_P_HLBL(___L3_u_23__3e_)
___DEF_P_HLBL(___L4_u_23__3e_)
___DEF_P_HLBL(___L5_u_23__3e_)
___DEF_P_HLBL(___L6_u_23__3e_)
___DEF_P_HLBL(___L7_u_23__3e_)
___DEF_P_HLBL(___L8_u_23__3e_)
___DEF_P_HLBL(___L9_u_23__3e_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__3e_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__3e_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L10_u_23__3e_)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___IF(___NULLP(___R3))
   ___GOTO(___L11_u_23__3e_)
   ___END_IF
   ___GOTO(___L25_u_23__3e_)
___DEF_GLBL(___L10_u_23__3e_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L25_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L11_u_23__3e_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__3e_)
___DEF_GLBL(___L12_u_23__3e_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L22_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L13_u_23__3e_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L20_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L14_u_23__3e_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L19_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L15_u_23__3e_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L18_u_23__3e_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__3e_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L17_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L16_u_23__3e_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_u_23__3e_)
___DEF_GLBL(___L17_u_23__3e_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_R1(___BOOLEAN(___F64GT(___F64V1,___F64V2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L18_u_23__3e_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L16_u_23__3e_)
   ___END_IF
   ___GOTO(___L17_u_23__3e_)
___DEF_GLBL(___L19_u_23__3e_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L15_u_23__3e_)
   ___END_IF
   ___GOTO(___L21_u_23__3e_)
___DEF_GLBL(___L20_u_23__3e_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L14_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L21_u_23__3e_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__3e_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__3e_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(5,___L5_u_23__3e_)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L23_u_23__3e_)
   ___END_IF
   ___IF(___NULLP(___STK(-5)))
   ___GOTO(___L27_u_23__3e_)
   ___END_IF
   ___SET_R1(___CAR(___STK(-5)))
   ___SET_R2(___CDR(___STK(-5)))
   ___SET_STK(-5,___R1)
   ___SET_STK(-4,___R2)
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(6))
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L13_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L22_u_23__3e_)
   ___SET_R1(___BOOLEAN(___FIXGT(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_SLBL(6,___L6_u_23__3e_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L24_u_23__3e_)
   ___END_IF
___DEF_GLBL(___L23_u_23__3e_)
   ___SET_R1(___FAL)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L24_u_23__3e_)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L27_u_23__3e_)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__3e_)
   ___GOTO(___L26_u_23__3e_)
___DEF_GLBL(___L25_u_23__3e_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__3e_)
___DEF_GLBL(___L26_u_23__3e_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_STK(3,___R3)
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__3e_)
   ___GOTO(___L12_u_23__3e_)
___DEF_GLBL(___L27_u_23__3e_)
   ___SET_R1(___TRU)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__3c__3d_
#undef ___PH_LBL0
#define ___PH_LBL0 195
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__3c__3d_)
___DEF_P_HLBL(___L1_u_23__3c__3d_)
___DEF_P_HLBL(___L2_u_23__3c__3d_)
___DEF_P_HLBL(___L3_u_23__3c__3d_)
___DEF_P_HLBL(___L4_u_23__3c__3d_)
___DEF_P_HLBL(___L5_u_23__3c__3d_)
___DEF_P_HLBL(___L6_u_23__3c__3d_)
___DEF_P_HLBL(___L7_u_23__3c__3d_)
___DEF_P_HLBL(___L8_u_23__3c__3d_)
___DEF_P_HLBL(___L9_u_23__3c__3d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__3c__3d_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__3c__3d_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L10_u_23__3c__3d_)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___IF(___NULLP(___R3))
   ___GOTO(___L11_u_23__3c__3d_)
   ___END_IF
   ___GOTO(___L25_u_23__3c__3d_)
___DEF_GLBL(___L10_u_23__3c__3d_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L25_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L11_u_23__3c__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__3c__3d_)
___DEF_GLBL(___L12_u_23__3c__3d_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L22_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L13_u_23__3c__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L20_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L14_u_23__3c__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L19_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L15_u_23__3c__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L18_u_23__3c__3d_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__3c__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L17_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L16_u_23__3c__3d_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_u_23__3c__3d_)
___DEF_GLBL(___L17_u_23__3c__3d_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_R1(___BOOLEAN(___F64LE(___F64V1,___F64V2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L18_u_23__3c__3d_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L16_u_23__3c__3d_)
   ___END_IF
   ___GOTO(___L17_u_23__3c__3d_)
___DEF_GLBL(___L19_u_23__3c__3d_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L15_u_23__3c__3d_)
   ___END_IF
   ___GOTO(___L21_u_23__3c__3d_)
___DEF_GLBL(___L20_u_23__3c__3d_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L14_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L21_u_23__3c__3d_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__3c__3d_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__3c__3d_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(5,___L5_u_23__3c__3d_)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L23_u_23__3c__3d_)
   ___END_IF
   ___IF(___NULLP(___STK(-5)))
   ___GOTO(___L27_u_23__3c__3d_)
   ___END_IF
   ___SET_R1(___CAR(___STK(-5)))
   ___SET_R2(___CDR(___STK(-5)))
   ___SET_STK(-5,___R1)
   ___SET_STK(-4,___R2)
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(6))
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L13_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L22_u_23__3c__3d_)
   ___SET_R1(___BOOLEAN(___FIXLE(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_SLBL(6,___L6_u_23__3c__3d_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L24_u_23__3c__3d_)
   ___END_IF
___DEF_GLBL(___L23_u_23__3c__3d_)
   ___SET_R1(___FAL)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L24_u_23__3c__3d_)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L27_u_23__3c__3d_)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__3c__3d_)
   ___GOTO(___L26_u_23__3c__3d_)
___DEF_GLBL(___L25_u_23__3c__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__3c__3d_)
___DEF_GLBL(___L26_u_23__3c__3d_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_STK(3,___R3)
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__3c__3d_)
   ___GOTO(___L12_u_23__3c__3d_)
___DEF_GLBL(___L27_u_23__3c__3d_)
   ___SET_R1(___TRU)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__3e__3d_
#undef ___PH_LBL0
#define ___PH_LBL0 206
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__3e__3d_)
___DEF_P_HLBL(___L1_u_23__3e__3d_)
___DEF_P_HLBL(___L2_u_23__3e__3d_)
___DEF_P_HLBL(___L3_u_23__3e__3d_)
___DEF_P_HLBL(___L4_u_23__3e__3d_)
___DEF_P_HLBL(___L5_u_23__3e__3d_)
___DEF_P_HLBL(___L6_u_23__3e__3d_)
___DEF_P_HLBL(___L7_u_23__3e__3d_)
___DEF_P_HLBL(___L8_u_23__3e__3d_)
___DEF_P_HLBL(___L9_u_23__3e__3d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__3e__3d_)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23__3e__3d_)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L10_u_23__3e__3d_)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___IF(___NULLP(___R3))
   ___GOTO(___L11_u_23__3e__3d_)
   ___END_IF
   ___GOTO(___L25_u_23__3e__3d_)
___DEF_GLBL(___L10_u_23__3e__3d_)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L25_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L11_u_23__3e__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__3e__3d_)
___DEF_GLBL(___L12_u_23__3e__3d_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L22_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L13_u_23__3e__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L20_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L14_u_23__3e__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L19_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L15_u_23__3e__3d_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L18_u_23__3e__3d_)
   ___END_IF
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23__3e__3d_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L17_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L16_u_23__3e__3d_)
   ___SET_F64(___F64V1,___F64FROMFIX(___R2))
   ___SET_R2(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(3,4096)
___DEF_SLBL(3,___L3_u_23__3e__3d_)
___DEF_GLBL(___L17_u_23__3e__3d_)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64UNBOX(___R2))
   ___SET_R1(___BOOLEAN(___F64GE(___F64V1,___F64V2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L18_u_23__3e__3d_)
   ___IF(___FIXNUMP(___R2))
   ___GOTO(___L16_u_23__3e__3d_)
   ___END_IF
   ___GOTO(___L17_u_23__3e__3d_)
___DEF_GLBL(___L19_u_23__3e__3d_)
   ___IF(___FLONUMP(___R2))
   ___GOTO(___L15_u_23__3e__3d_)
   ___END_IF
   ___GOTO(___L21_u_23__3e__3d_)
___DEF_GLBL(___L20_u_23__3e__3d_)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L14_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L21_u_23__3e__3d_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM__3e__3d_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23__3e__3d_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(5,___L5_u_23__3e__3d_)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L23_u_23__3e__3d_)
   ___END_IF
   ___IF(___NULLP(___STK(-5)))
   ___GOTO(___L27_u_23__3e__3d_)
   ___END_IF
   ___SET_R1(___CAR(___STK(-5)))
   ___SET_R2(___CDR(___STK(-5)))
   ___SET_STK(-5,___R1)
   ___SET_STK(-4,___R2)
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(6))
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L13_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L22_u_23__3e__3d_)
   ___SET_R1(___BOOLEAN(___FIXGE(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_SLBL(6,___L6_u_23__3e__3d_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L24_u_23__3e__3d_)
   ___END_IF
___DEF_GLBL(___L23_u_23__3e__3d_)
   ___SET_R1(___FAL)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L24_u_23__3e__3d_)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L27_u_23__3e__3d_)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__3e__3d_)
   ___GOTO(___L26_u_23__3e__3d_)
___DEF_GLBL(___L25_u_23__3e__3d_)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__3e__3d_)
___DEF_GLBL(___L26_u_23__3e__3d_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___SET_STK(3,___R3)
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__3e__3d_)
   ___GOTO(___L12_u_23__3e__3d_)
___DEF_GLBL(___L27_u_23__3e__3d_)
   ___SET_R1(___TRU)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_bitwise_2d_and
#undef ___PH_LBL0
#define ___PH_LBL0 217
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L1_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L2_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L3_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L4_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L5_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L6_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L7_u_23_bitwise_2d_and)
___DEF_P_HLBL(___L8_u_23_bitwise_2d_and)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_bitwise_2d_and)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23_bitwise_2d_and)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L9_u_23_bitwise_2d_and)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___GOTO(___L10_u_23_bitwise_2d_and)
___DEF_GLBL(___L9_u_23_bitwise_2d_and)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
___DEF_GLBL(___L10_u_23_bitwise_2d_and)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_bitwise_2d_and)
___DEF_GLBL(___L11_u_23_bitwise_2d_and)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L17_u_23_bitwise_2d_and)
   ___END_IF
   ___SET_R1(___FIXAND(___R1,___R2))
   ___IF(___NULLP(___R3))
   ___GOTO(___L16_u_23_bitwise_2d_and)
   ___END_IF
___DEF_GLBL(___L12_u_23_bitwise_2d_and)
   ___SET_R2(___CAR(___R3))
   ___SET_R3(___CDR(___R3))
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___ADJFP(8)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_bitwise_2d_and)
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(3,___L3_u_23_bitwise_2d_and)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_and)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R0(___LBL(4))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(4,___L4_u_23_bitwise_2d_and)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_and)
   ___END_IF
   ___SET_R1(___FIXAND(___STK(-6),___STK(-5)))
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_and)
   ___END_IF
   ___GOTO(___L13_u_23_bitwise_2d_and)
___DEF_SLBL(5,___L5_u_23_bitwise_2d_and)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_and)
   ___END_IF
___DEF_GLBL(___L13_u_23_bitwise_2d_and)
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23_bitwise_2d_and)
   ___GOTO(___L11_u_23_bitwise_2d_and)
___DEF_GLBL(___L14_u_23_bitwise_2d_and)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L15_u_23_bitwise_2d_and)
   ___SET_R3(___STK(-5))
   ___SET_R2(___STK(-6))
   ___SET_R1(___SYM_bitwise_2d_and)
   ___SET_R0(___LBL(5))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(7,___L7_u_23_bitwise_2d_and)
   ___SET_R3(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L12_u_23_bitwise_2d_and)
   ___END_IF
___DEF_GLBL(___L16_u_23_bitwise_2d_and)
   ___JUMPRET(___R0)
___DEF_GLBL(___L17_u_23_bitwise_2d_and)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_bitwise_2d_and)
   ___ADJFP(8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23_bitwise_2d_and)
   ___SET_R0(___LBL(7))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_bitwise_2d_or
#undef ___PH_LBL0
#define ___PH_LBL0 227
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L1_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L2_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L3_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L4_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L5_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L6_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L7_u_23_bitwise_2d_or)
___DEF_P_HLBL(___L8_u_23_bitwise_2d_or)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_bitwise_2d_or)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23_bitwise_2d_or)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L9_u_23_bitwise_2d_or)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___GOTO(___L10_u_23_bitwise_2d_or)
___DEF_GLBL(___L9_u_23_bitwise_2d_or)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
___DEF_GLBL(___L10_u_23_bitwise_2d_or)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_bitwise_2d_or)
___DEF_GLBL(___L11_u_23_bitwise_2d_or)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L17_u_23_bitwise_2d_or)
   ___END_IF
   ___SET_R1(___FIXIOR(___R1,___R2))
   ___IF(___NULLP(___R3))
   ___GOTO(___L16_u_23_bitwise_2d_or)
   ___END_IF
___DEF_GLBL(___L12_u_23_bitwise_2d_or)
   ___SET_R2(___CAR(___R3))
   ___SET_R3(___CDR(___R3))
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___ADJFP(8)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_bitwise_2d_or)
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(3,___L3_u_23_bitwise_2d_or)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_or)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R0(___LBL(4))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(4,___L4_u_23_bitwise_2d_or)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_or)
   ___END_IF
   ___SET_R1(___FIXIOR(___STK(-6),___STK(-5)))
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_or)
   ___END_IF
   ___GOTO(___L13_u_23_bitwise_2d_or)
___DEF_SLBL(5,___L5_u_23_bitwise_2d_or)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_or)
   ___END_IF
___DEF_GLBL(___L13_u_23_bitwise_2d_or)
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23_bitwise_2d_or)
   ___GOTO(___L11_u_23_bitwise_2d_or)
___DEF_GLBL(___L14_u_23_bitwise_2d_or)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L15_u_23_bitwise_2d_or)
   ___SET_R3(___STK(-5))
   ___SET_R2(___STK(-6))
   ___SET_R1(___SYM_bitwise_2d_or)
   ___SET_R0(___LBL(5))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(7,___L7_u_23_bitwise_2d_or)
   ___SET_R3(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L12_u_23_bitwise_2d_or)
   ___END_IF
___DEF_GLBL(___L16_u_23_bitwise_2d_or)
   ___JUMPRET(___R0)
___DEF_GLBL(___L17_u_23_bitwise_2d_or)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_bitwise_2d_or)
   ___ADJFP(8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23_bitwise_2d_or)
   ___SET_R0(___LBL(7))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_bitwise_2d_xor
#undef ___PH_LBL0
#define ___PH_LBL0 237
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L1_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L2_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L3_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L4_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L5_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L6_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L7_u_23_bitwise_2d_xor)
___DEF_P_HLBL(___L8_u_23_bitwise_2d_xor)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_bitwise_2d_xor)
   ___IF_NARGS_EQ(1,___SET_R2(___ABSENT) ___SET_R3(___NUL))
   ___IF_NARGS_EQ(2,___SET_R3(___NUL))
   ___GET_REST(0,1,1,0)
___DEF_GLBL(___L_u_23_bitwise_2d_xor)
   ___IF(___NOT(___EQP(___R2,___ABSENT)))
   ___GOTO(___L9_u_23_bitwise_2d_xor)
   ___END_IF
   ___SET_STK(1,___R1)
   ___ADJFP(1)
   ___GOTO(___L10_u_23_bitwise_2d_xor)
___DEF_GLBL(___L9_u_23_bitwise_2d_xor)
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___ADJFP(1)
___DEF_GLBL(___L10_u_23_bitwise_2d_xor)
   ___SET_R2(___R1)
   ___SET_R1(___STK(0))
   ___ADJFP(-1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_bitwise_2d_xor)
___DEF_GLBL(___L11_u_23_bitwise_2d_xor)
   ___IF(___NOT(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2))))
   ___GOTO(___L17_u_23_bitwise_2d_xor)
   ___END_IF
   ___SET_R1(___FIXXOR(___R1,___R2))
   ___IF(___NULLP(___R3))
   ___GOTO(___L16_u_23_bitwise_2d_xor)
   ___END_IF
___DEF_GLBL(___L12_u_23_bitwise_2d_xor)
   ___SET_R2(___CAR(___R3))
   ___SET_R3(___CDR(___R3))
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___ADJFP(8)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_bitwise_2d_xor)
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(3,___L3_u_23_bitwise_2d_xor)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_xor)
   ___END_IF
   ___SET_R1(___STK(-5))
   ___SET_R0(___LBL(4))
   ___JUMPINT(___SET_NARGS(1),___PRC(79),___L_fix_3f_)
___DEF_SLBL(4,___L4_u_23_bitwise_2d_xor)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23_bitwise_2d_xor)
   ___END_IF
   ___SET_R1(___FIXXOR(___STK(-6),___STK(-5)))
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_xor)
   ___END_IF
   ___GOTO(___L13_u_23_bitwise_2d_xor)
___DEF_SLBL(5,___L5_u_23_bitwise_2d_xor)
   ___IF(___NULLP(___STK(-4)))
   ___GOTO(___L14_u_23_bitwise_2d_xor)
   ___END_IF
___DEF_GLBL(___L13_u_23_bitwise_2d_xor)
   ___SET_R3(___CDR(___STK(-4)))
   ___SET_R2(___CAR(___STK(-4)))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23_bitwise_2d_xor)
   ___GOTO(___L11_u_23_bitwise_2d_xor)
___DEF_GLBL(___L14_u_23_bitwise_2d_xor)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L15_u_23_bitwise_2d_xor)
   ___SET_R3(___STK(-5))
   ___SET_R2(___STK(-6))
   ___SET_R1(___SYM_bitwise_2d_xor)
   ___SET_R0(___LBL(5))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_SLBL(7,___L7_u_23_bitwise_2d_xor)
   ___SET_R3(___STK(-6))
   ___SET_R0(___STK(-7))
   ___ADJFP(-8)
   ___IF(___NOT(___NULLP(___R3)))
   ___GOTO(___L12_u_23_bitwise_2d_xor)
   ___END_IF
___DEF_GLBL(___L16_u_23_bitwise_2d_xor)
   ___JUMPRET(___R0)
___DEF_GLBL(___L17_u_23_bitwise_2d_xor)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R3)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_bitwise_2d_xor)
   ___ADJFP(8)
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23_bitwise_2d_xor)
   ___SET_R0(___LBL(7))
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_quotient
#undef ___PH_LBL0
#define ___PH_LBL0 247
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_quotient)
___DEF_P_HLBL(___L1_u_23_quotient)
___DEF_P_HLBL(___L2_u_23_quotient)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_quotient)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_quotient)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L3_u_23_quotient)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L3_u_23_quotient)
   ___END_IF
   ___IF(___NOT(___EQP(___R2,___FIX(0L))))
   ___GOTO(___L4_u_23_quotient)
   ___END_IF
___DEF_GLBL(___L3_u_23_quotient)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_quotient)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_quotient)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L4_u_23_quotient)
   ___IF(___NOT(___EQP(___R2,___FIX(-1L))))
   ___GOTO(___L5_u_23_quotient)
   ___END_IF
   ___SET_R3(___FIXNEGP(___R1))
   ___GOTO(___L6_u_23_quotient)
___DEF_GLBL(___L5_u_23_quotient)
   ___SET_R3(___FIXQUO(___R1,___R2))
___DEF_GLBL(___L6_u_23_quotient)
   ___SET_STK(1,___R1)
   ___SET_R1(___R3)
   ___ADJFP(1)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L7_u_23_quotient)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___STK(0))
   ___SET_R1(___SYM_overflow)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_quotient)
   ___ADJFP(-1)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L7_u_23_quotient)
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_remainder
#undef ___PH_LBL0
#define ___PH_LBL0 251
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_remainder)
___DEF_P_HLBL(___L1_u_23_remainder)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_remainder)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_remainder)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L2_u_23_remainder)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L2_u_23_remainder)
   ___END_IF
   ___IF(___NOT(___EQP(___R2,___FIX(0L))))
   ___GOTO(___L3_u_23_remainder)
   ___END_IF
___DEF_GLBL(___L2_u_23_remainder)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_remainder)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_remainder)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_remainder)
   ___SET_R1(___FIXREM(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_shift_2d_left
#undef ___PH_LBL0
#define ___PH_LBL0 254
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_shift_2d_left)
___DEF_P_HLBL(___L1_u_23_shift_2d_left)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_shift_2d_left)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_shift_2d_left)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L2_u_23_shift_2d_left)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L2_u_23_shift_2d_left)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L2_u_23_shift_2d_left)
   ___END_IF
   ___IF(___FIXLE(___R2,___FIX(60L)))
   ___GOTO(___L3_u_23_shift_2d_left)
   ___END_IF
___DEF_GLBL(___L2_u_23_shift_2d_left)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_shift_2d_left)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_shift_2d_left)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_shift_2d_left)
   ___SET_R1(___FIXWRAPASHL(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_shift_2d_right
#undef ___PH_LBL0
#define ___PH_LBL0 257
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_shift_2d_right)
___DEF_P_HLBL(___L1_u_23_shift_2d_right)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_shift_2d_right)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_shift_2d_right)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L2_u_23_shift_2d_right)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L2_u_23_shift_2d_right)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L2_u_23_shift_2d_right)
   ___END_IF
   ___IF(___FIXLE(___R2,___FIX(60L)))
   ___GOTO(___L3_u_23_shift_2d_right)
   ___END_IF
___DEF_GLBL(___L2_u_23_shift_2d_right)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_shift_2d_right)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_shift_2d_right)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_shift_2d_right)
   ___SET_R1(___FIXASHR(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_wrap_2b_
#undef ___PH_LBL0
#define ___PH_LBL0 260
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_wrap_2b_)
___DEF_P_HLBL(___L1_u_23_wrap_2b_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_wrap_2b_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_wrap_2b_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L2_u_23_wrap_2b_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_wrap_2b_)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_wrap_2b_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L2_u_23_wrap_2b_)
   ___SET_R1(___FIXWRAPADD(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_wrap_2d_
#undef ___PH_LBL0
#define ___PH_LBL0 263
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_wrap_2d_)
___DEF_P_HLBL(___L1_u_23_wrap_2d_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_wrap_2d_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_wrap_2d_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L2_u_23_wrap_2d_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_wrap_2d_)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_wrap_2d_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L2_u_23_wrap_2d_)
   ___SET_R1(___FIXWRAPSUB(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_wrap_2a_
#undef ___PH_LBL0
#define ___PH_LBL0 266
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_wrap_2a_)
___DEF_P_HLBL(___L1_u_23_wrap_2a_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_wrap_2a_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_wrap_2a_)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L2_u_23_wrap_2a_)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_wrap_2a_)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_wrap_2a_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L2_u_23_wrap_2a_)
   ___SET_R1(___FIXWRAPMUL(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_fixnum_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 269
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_fixnum_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_fixnum_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_fixnum_3f_)
   ___SET_R1(___BOOLEAN(___FIXNUMP(___R1)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flonum_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 271
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flonum_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flonum_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flonum_3f_)
   ___SET_R1(___BOOLEAN(___FLONUMP(___R1)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_fixnum_2d__3e_flonum
#undef ___PH_LBL0
#define ___PH_LBL0 273
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_fixnum_2d__3e_flonum)
___DEF_P_HLBL(___L1_u_23_fixnum_2d__3e_flonum)
___DEF_P_HLBL(___L2_u_23_fixnum_2d__3e_flonum)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_fixnum_2d__3e_flonum)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_fixnum_2d__3e_flonum)
   ___IF(___FIXNUMP(___R1))
   ___GOTO(___L3_u_23_fixnum_2d__3e_flonum)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_fixnum_2d__3e_flonum)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_fixnum_2d__3e_flonum)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_fixnum_2d__3e_flonum)
   ___SET_F64(___F64V1,___F64FROMFIX(___R1))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23_fixnum_2d__3e_flonum)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flonum_2d__3e_fixnum
#undef ___PH_LBL0
#define ___PH_LBL0 277
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flonum_2d__3e_fixnum)
___DEF_P_HLBL(___L1_u_23_flonum_2d__3e_fixnum)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flonum_2d__3e_fixnum)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flonum_2d__3e_fixnum)
   ___IF(___NOT(___FLONUMP(___R1)))
   ___GOTO(___L2_u_23_flonum_2d__3e_fixnum)
   ___END_IF
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___IF(___NOT(___F64LE(-1.152921504606847e18,___F64V1)))
   ___GOTO(___L2_u_23_flonum_2d__3e_fixnum)
   ___END_IF
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___IF(___F64LT(___F64V1,1.152921504606847e18))
   ___GOTO(___L3_u_23_flonum_2d__3e_fixnum)
   ___END_IF
___DEF_GLBL(___L2_u_23_flonum_2d__3e_fixnum)
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_flonum_2d__3e_fixnum)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_flonum_2d__3e_fixnum)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_flonum_2d__3e_fixnum)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_R1(___F64TOFIX(___F64V1))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flsqrt
#undef ___PH_LBL0
#define ___PH_LBL0 280
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flsqrt)
___DEF_P_HLBL(___L1_u_23_flsqrt)
___DEF_P_HLBL(___L2_u_23_flsqrt)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flsqrt)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flsqrt)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L3_u_23_flsqrt)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_flsqrt)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_flsqrt)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_flsqrt)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64SQRT(___F64V1))
   ___SET_R1(___F64BOX(___F64V2))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23_flsqrt)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flfloor
#undef ___PH_LBL0
#define ___PH_LBL0 284
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1) ___D_F64(___F64V2) \

#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flfloor)
___DEF_P_HLBL(___L1_u_23_flfloor)
___DEF_P_HLBL(___L2_u_23_flfloor)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flfloor)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flfloor)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L3_u_23_flfloor)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_flfloor)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_flfloor)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_flfloor)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64FLOOR(___F64V1))
   ___SET_R1(___F64BOX(___F64V2))
   ___CHECK_HEAP_FLO(2,4096)
___DEF_SLBL(2,___L2_u_23_flfloor)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flonum_2d_high
#undef ___PH_LBL0
#define ___PH_LBL0 288
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flonum_2d_high)
___DEF_P_HLBL(___L1_u_23_flonum_2d_high)
___DEF_P_HLBL(___L2_u_23_flonum_2d_high)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flonum_2d_high)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flonum_2d_high)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L3_u_23_flonum_2d_high)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_flonum_2d_high)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_flonum_2d_high)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_flonum_2d_high)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___BEGIN_ALLOC_F64VECTOR(1UL)
   ___ADD_F64VECTOR_ELEM(0,___F64V1)
   ___END_ALLOC_F64VECTOR(1)
   ___SET_R1(___GET_F64VECTOR(1))
   ___SET_R1(___U32VECTORREF(___R1,___FIX(1L)))
   ___CHECK_HEAP(2,4096)
___DEF_SLBL(2,___L2_u_23_flonum_2d_high)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_flonum_2d_low
#undef ___PH_LBL0
#define ___PH_LBL0 292
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_flonum_2d_low)
___DEF_P_HLBL(___L1_u_23_flonum_2d_low)
___DEF_P_HLBL(___L2_u_23_flonum_2d_low)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_flonum_2d_low)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_flonum_2d_low)
   ___IF(___FLONUMP(___R1))
   ___GOTO(___L3_u_23_flonum_2d_low)
   ___END_IF
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_flonum_2d_low)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_flonum_2d_low)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_flonum_2d_low)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___BEGIN_ALLOC_F64VECTOR(1UL)
   ___ADD_F64VECTOR_ELEM(0,___F64V1)
   ___END_ALLOC_F64VECTOR(1)
   ___SET_R1(___GET_F64VECTOR(1))
   ___SET_R1(___U32VECTORREF(___R1,___FIX(0L)))
   ___CHECK_HEAP(2,4096)
___DEF_SLBL(2,___L2_u_23_flonum_2d_low)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_make_2d_flonum
#undef ___PH_LBL0
#define ___PH_LBL0 296
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_F64(___F64V1)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_make_2d_flonum)
___DEF_P_HLBL(___L1_u_23_make_2d_flonum)
___DEF_P_HLBL(___L2_u_23_make_2d_flonum)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_make_2d_flonum)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_make_2d_flonum)
   ___IF(___FIXNUMSP(___FIXNUMSP2(___FIXNUMSP1(___R1),___R2)))
   ___GOTO(___L3_u_23_make_2d_flonum)
   ___END_IF
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_make_2d_flonum)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_make_2d_flonum)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_make_2d_flonum)
   ___BEGIN_ALLOC_F64VECTOR(1UL)
   ___ADD_F64VECTOR_ELEM(0,0.)
   ___END_ALLOC_F64VECTOR(1)
   ___SET_R3(___GET_F64VECTOR(1))
   ___SET_R2(___FIXAND(___R2,___BIGFIX(6,4294967295LL)))
   ___U32VECTORSET(___R3,___FIX(0L),___R2)
   ___SET_R1(___FIXAND(___R1,___BIGFIX(6,4294967295LL)))
   ___U32VECTORSET(___R3,___FIX(1L),___R1)
   ___SET_F64(___F64V1,___F64VECTORREF(___R3,___FIX(0L)))
   ___SET_R1(___F64BOX(___F64V1))
   ___CHECK_HEAP(2,4096)
___DEF_SLBL(2,___L2_u_23_make_2d_flonum)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_index_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 300
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_index_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_index_3f_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_index_3f_)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L1_index_3f_)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R1)))
   ___GOTO(___L1_index_3f_)
   ___END_IF
   ___SET_R1(___BOOLEAN(___FIXLT(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_index_3f_)
   ___SET_R1(___FAL)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_range_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 302
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_range_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_range_3f_)
   ___IF_NARGS_EQ(3,___NOTHING)
   ___WRONG_NARGS(0,3,0,0)
___DEF_GLBL(___L_range_3f_)
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L1_range_3f_)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R3)))
   ___GOTO(___L1_range_3f_)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L1_range_3f_)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R3)))
   ___GOTO(___L1_range_3f_)
   ___END_IF
   ___SET_R2(___FIXADD(___R2,___R3))
   ___SET_R1(___STRINGLENGTH(___R1))
   ___SET_R1(___BOOLEAN(___FIXLE(___R2,___R1)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_range_3f_)
   ___SET_R1(___FAL)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_byte_2d_ref
#undef ___PH_LBL0
#define ___PH_LBL0 304
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_byte_2d_ref)
___DEF_P_HLBL(___L1_u_23_byte_2d_ref)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_byte_2d_ref)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_byte_2d_ref)
   ___IF(___NOT(___STRINGP(___R1)))
   ___GOTO(___L2_u_23_byte_2d_ref)
   ___END_IF
   ___SET_R3(___STRINGLENGTH(___R1))
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L2_u_23_byte_2d_ref)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L2_u_23_byte_2d_ref)
   ___END_IF
   ___IF(___FIXLT(___R2,___R3))
   ___GOTO(___L3_u_23_byte_2d_ref)
   ___END_IF
___DEF_GLBL(___L2_u_23_byte_2d_ref)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_byte_2d_ref)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_byte_2d_ref)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_byte_2d_ref)
   ___SET_R1(___STRINGREF(___R1,___R2))
   ___SET_R1(___FIXFROMCHR(___R1))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_byte_2d_set_21_
#undef ___PH_LBL0
#define ___PH_LBL0 307
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_byte_2d_set_21_)
___DEF_P_HLBL(___L1_u_23_byte_2d_set_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_byte_2d_set_21_)
   ___IF_NARGS_EQ(3,___NOTHING)
   ___WRONG_NARGS(0,3,0,0)
___DEF_GLBL(___L_u_23_byte_2d_set_21_)
   ___IF(___NOT(___STRINGP(___R1)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___SET_R4(___STRINGLENGTH(___R1))
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___IF(___NOT(___FIXLT(___R2,___R4)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R3)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R3)))
   ___GOTO(___L2_u_23_byte_2d_set_21_)
   ___END_IF
   ___IF(___FIXLT(___R3,___FIX(256L)))
   ___GOTO(___L3_u_23_byte_2d_set_21_)
   ___END_IF
___DEF_GLBL(___L2_u_23_byte_2d_set_21_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_byte_2d_set_21_)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_byte_2d_set_21_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L3_u_23_byte_2d_set_21_)
   ___SET_R3(___FIXTOCHR(___R3))
   ___STRINGSET(___R1,___R2,___R3)
   ___SET_R1(___VOID)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_make_2d_string
#undef ___PH_LBL0
#define ___PH_LBL0 310
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_make_2d_string)
___DEF_P_HLBL(___L1_u_23_make_2d_string)
___DEF_P_HLBL(___L2_u_23_make_2d_string)
___DEF_P_HLBL(___L3_u_23_make_2d_string)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_make_2d_string)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_make_2d_string)
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L5_u_23_make_2d_string)
   ___END_IF
   ___IF(___NOT(___FIXGE(___R1,___FIX(0L))))
   ___GOTO(___L5_u_23_make_2d_string)
   ___END_IF
   ___IF(___NOT(___FIXNUMP(___R2)))
   ___GOTO(___L5_u_23_make_2d_string)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R2)))
   ___GOTO(___L5_u_23_make_2d_string)
   ___END_IF
   ___IF(___NOT(___FIXLT(___R2,___FIX(256L))))
   ___GOTO(___L5_u_23_make_2d_string)
   ___END_IF
   ___SET_R2(___FIXTOCHR(___R2))
   ___IF(___FIXLE(___R1,___FIX(253L)))
   ___GOTO(___L4_u_23_make_2d_string)
   ___END_IF
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_make_2d_string)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_make_2d_string)
___DEF_GLBL(___L4_u_23_make_2d_string)
   ___MAKESTRINGSMALL2(___R1,___R2)
   ___SET_R1(___GET_SMALL_ALLOC)
   ___CHECK_HEAP(2,4096)
___DEF_SLBL(2,___L2_u_23_make_2d_string)
   ___JUMPRET(___R0)
___DEF_GLBL(___L5_u_23_make_2d_string)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_make_2d_string)
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23_make_2d_string)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_string_2d_copy_21_
#undef ___PH_LBL0
#define ___PH_LBL0 315
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_string_2d_copy_21_)
___DEF_P_HLBL(___L1_u_23_string_2d_copy_21_)
___DEF_P_HLBL(___L2_u_23_string_2d_copy_21_)
___DEF_P_HLBL(___L3_u_23_string_2d_copy_21_)
___DEF_P_HLBL(___L4_u_23_string_2d_copy_21_)
___DEF_P_HLBL(___L5_u_23_string_2d_copy_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_string_2d_copy_21_)
   ___IF_NARGS_EQ(5,___NOTHING)
   ___WRONG_NARGS(0,5,0,0)
___DEF_GLBL(___L_u_23_string_2d_copy_21_)
   ___IF(___NOT(___STRINGP(___STK(-1))))
   ___GOTO(___L7_u_23_string_2d_copy_21_)
   ___END_IF
   ___IF(___NOT(___STRINGP(___R1)))
   ___GOTO(___L7_u_23_string_2d_copy_21_)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___SET_R2(___STK(0))
   ___SET_R1(___STK(-1))
   ___ADJFP(10)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_string_2d_copy_21_)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(3),___PRC(302),___L_range_3f_)
___DEF_SLBL(2,___L2_u_23_string_2d_copy_21_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L9_u_23_string_2d_copy_21_)
   ___END_IF
   ___GOTO(___L6_u_23_string_2d_copy_21_)
___DEF_SLBL(3,___L3_u_23_string_2d_copy_21_)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L8_u_23_string_2d_copy_21_)
   ___END_IF
___DEF_GLBL(___L6_u_23_string_2d_copy_21_)
   ___SET_R1(___STK(-8))
   ___SET_R0(___STK(-9))
   ___ADJFP(-10)
___DEF_GLBL(___L7_u_23_string_2d_copy_21_)
   ___SET_R3(___R1)
   ___SET_R2(___STK(-1))
   ___SET_R1(___SYM_string_2d_copy_21_)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23_string_2d_copy_21_)
   ___ADJFP(-2)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L8_u_23_string_2d_copy_21_)
   ___SET_STK(-3,___STK(-8))
   ___SET_STK(-2,___STK(-7))
   ___SET_R1(___FIXADD(___STK(-7),___STK(-6)))
   ___SET_R3(___STK(-10))
   ___SET_R2(___STK(-11))
   ___SET_R0(___LBL(5))
   ___ADJFP(-2)
   ___JUMPPRM(___SET_NARGS(5),___PRM__23__23_substring_2d_move_21_)
___DEF_SLBL(5,___L5_u_23_string_2d_copy_21_)
   ___SET_R1(___VOID)
   ___ADJFP(-8)
   ___JUMPRET(___STK(3))
___DEF_GLBL(___L9_u_23_string_2d_copy_21_)
   ___SET_R3(___STK(-6))
   ___SET_R2(___STK(-7))
   ___SET_R1(___STK(-8))
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(3),___PRC(302),___L_range_3f_)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_string_3d__3f_
#undef ___PH_LBL0
#define ___PH_LBL0 322
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_string_3d__3f_)
___DEF_P_HLBL(___L1_u_23_string_3d__3f_)
___DEF_P_HLBL(___L2_u_23_string_3d__3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_string_3d__3f_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_string_3d__3f_)
   ___IF(___NOT(___STRINGP(___R1)))
   ___GOTO(___L3_u_23_string_3d__3f_)
   ___END_IF
   ___IF(___NOT(___STRINGP(___R2)))
   ___GOTO(___L3_u_23_string_3d__3f_)
   ___END_IF
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_string_3d__3f_)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_string_3d__3f_)
___DEF_GLBL(___L3_u_23_string_3d__3f_)
   ___SET_R3(___R2)
   ___SET_R2(___R1)
   ___SET_R1(___SYM_string_3d__3f_)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_string_3d__3f_)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_string_2d_hash
#undef ___PH_LBL0
#define ___PH_LBL0 326
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_string_2d_hash)
___DEF_P_HLBL(___L1_u_23_string_2d_hash)
___DEF_P_HLBL(___L2_u_23_string_2d_hash)
___DEF_P_HLBL(___L3_u_23_string_2d_hash)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_string_2d_hash)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_string_2d_hash)
   ___IF(___NOT(___STRINGP(___R1)))
   ___GOTO(___L7_u_23_string_2d_hash)
   ___END_IF
   ___SET_R2(___STRINGLENGTH(___R1))
   ___SET_STK(1,___R1)
   ___SET_R1(___R2)
   ___SET_R3(___FIX(5381L))
   ___SET_R2(___FIX(0L))
   ___ADJFP(1)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_string_2d_hash)
   ___GOTO(___L5_u_23_string_2d_hash)
___DEF_GLBL(___L4_u_23_string_2d_hash)
   ___SET_R4(___FIXADD(___R2,___FIX(1L)))
   ___SET_R2(___STRINGREF(___STK(0),___R2))
   ___SET_R2(___FIXFROMCHR(___R2))
   ___SET_R3(___FIXWRAPMUL(___R3,___FIX(33L)))
   ___SET_R2(___FIXWRAPADD(___R3,___R2))
   ___IF(___NOT(___FIXLT(___R4,___R1)))
   ___GOTO(___L6_u_23_string_2d_hash)
   ___END_IF
   ___SET_R3(___FIXADD(___R4,___FIX(1L)))
   ___SET_R4(___STRINGREF(___STK(0),___R4))
   ___SET_R4(___FIXFROMCHR(___R4))
   ___SET_R2(___FIXWRAPMUL(___R2,___FIX(33L)))
   ___SET_R2(___FIXWRAPADD(___R2,___R4))
   ___IF(___NOT(___FIXLT(___R3,___R1)))
   ___GOTO(___L6_u_23_string_2d_hash)
   ___END_IF
   ___SET_R4(___STRINGREF(___STK(0),___R3))
   ___SET_R4(___FIXFROMCHR(___R4))
   ___SET_R2(___FIXWRAPMUL(___R2,___FIX(33L)))
   ___SET_R2(___FIXWRAPADD(___R2,___R4))
   ___SET_STK(1,___R3)
   ___SET_R3(___R2)
   ___SET_R2(___FIXADD(___STK(1),___FIX(1L)))
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_string_2d_hash)
___DEF_GLBL(___L5_u_23_string_2d_hash)
   ___IF(___FIXLT(___R2,___R1))
   ___GOTO(___L4_u_23_string_2d_hash)
   ___END_IF
   ___SET_R1(___FIXAND(___R3,___BIGFIX(0,1152921504606846975LL)))
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_GLBL(___L6_u_23_string_2d_hash)
   ___SET_R1(___FIXAND(___R2,___BIGFIX(0,1152921504606846975LL)))
   ___ADJFP(-1)
   ___JUMPRET(___R0)
___DEF_GLBL(___L7_u_23_string_2d_hash)
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_string_2d_hash)
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23_string_2d_hash)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_closure_2d_parts
#undef ___PH_LBL0
#define ___PH_LBL0 331
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_closure_2d_parts)
___DEF_P_HLBL(___L1_u_23__25_closure_2d_parts)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_closure_2d_parts)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23__25_closure_2d_parts)
   ___BEGIN_ALLOC_VECTOR(1UL)
   ___ADD_VECTOR_ELEM(0,___FAL)
   ___END_ALLOC_VECTOR(1)
   ___SET_R1(___GET_VECTOR(1))
   ___CHECK_HEAP(1,4096)
___DEF_SLBL(1,___L1_u_23__25_closure_2d_parts)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_symbol_2d_name
#undef ___PH_LBL0
#define ___PH_LBL0 334
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_symbol_2d_name)
___DEF_P_HLBL(___L1_u_23_symbol_2d_name)
___DEF_P_HLBL(___L2_u_23_symbol_2d_name)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_symbol_2d_name)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_symbol_2d_name)
   ___IF(___NOT(___SYMBOLP(___R1)))
   ___GOTO(___L4_u_23_symbol_2d_name)
   ___END_IF
   ___IF(___SYMBOL2STRINGP_NOTFALSEP(___R2,___R1))
   ___GOTO(___L3_u_23_symbol_2d_name)
   ___END_IF
   ___SET_R2(___FAL)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_symbol_2d_name)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_symbol_2d__3e_string)
___DEF_GLBL(___L3_u_23_symbol_2d_name)
   ___SET_R1(___R2)
   ___JUMPRET(___R0)
___DEF_GLBL(___L4_u_23_symbol_2d_name)
   ___SET_R2(___R1)
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_symbol_2d_name)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_symbol_2d_name)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_symbol_2d_hash
#undef ___PH_LBL0
#define ___PH_LBL0 338
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_symbol_2d_hash)
___DEF_P_HLBL(___L1_u_23_symbol_2d_hash)
___DEF_P_HLBL(___L2_u_23_symbol_2d_hash)
___DEF_P_HLBL(___L3_u_23_symbol_2d_hash)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_symbol_2d_hash)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_symbol_2d_hash)
   ___SET_STK(1,___R0)
   ___ADJFP(4)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_symbol_2d_hash)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(334),___L_u_23_symbol_2d_name)
___DEF_SLBL(2,___L2_u_23_symbol_2d_hash)
   ___SET_R0(___STK(-3))
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23_symbol_2d_hash)
   ___ADJFP(-4)
   ___JUMPINT(___SET_NARGS(1),___PRC(326),___L_u_23_string_2d_hash)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_symbol_2d_bound_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 343
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_symbol_2d_bound_3f_)
___DEF_P_HLBL(___L1_u_23_symbol_2d_bound_3f_)
___DEF_P_HLBL(___L2_u_23_symbol_2d_bound_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_symbol_2d_bound_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_symbol_2d_bound_3f_)
   ___SET_STK(1,___R0)
   ___ADJFP(4)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_symbol_2d_bound_3f_)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(11),___L_user_2d_var)
___DEF_SLBL(2,___L2_u_23_symbol_2d_bound_3f_)
   ___SET_R1(___GLOBALVARREF(___R1))
   ___SET_R1(___BOOLEAN(___UNBOUNDP(___R1)))
   ___SET_R1(___BOOLEAN(___FALSEP(___R1)))
   ___ADJFP(-4)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_symbol_2d_value
#undef ___PH_LBL0
#define ___PH_LBL0 347
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_symbol_2d_value)
___DEF_P_HLBL(___L1_u_23_symbol_2d_value)
___DEF_P_HLBL(___L2_u_23_symbol_2d_value)
___DEF_P_HLBL(___L3_u_23_symbol_2d_value)
___DEF_P_HLBL(___L4_u_23_symbol_2d_value)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_symbol_2d_value)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_symbol_2d_value)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___ADJFP(8)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_symbol_2d_value)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(343),___L_u_23_symbol_2d_bound_3f_)
___DEF_SLBL(2,___L2_u_23_symbol_2d_value)
   ___IF(___NOTFALSEP(___R1))
   ___GOTO(___L5_u_23_symbol_2d_value)
   ___END_IF
   ___SET_R2(___STK(-6))
   ___SET_R3(___FAL)
   ___SET_R1(___SYM_unbound)
   ___SET_R0(___STK(-7))
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23_symbol_2d_value)
   ___ADJFP(-8)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L5_u_23_symbol_2d_value)
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(4))
   ___ADJFP(-4)
   ___JUMPINT(___SET_NARGS(1),___PRC(11),___L_user_2d_var)
___DEF_SLBL(4,___L4_u_23_symbol_2d_value)
   ___SET_R1(___GLOBALVARREF(___R1))
   ___ADJFP(-4)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_set_2d_symbol_2d_value_21_
#undef ___PH_LBL0
#define ___PH_LBL0 353
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_set_2d_symbol_2d_value_21_)
___DEF_P_HLBL(___L1_u_23_set_2d_symbol_2d_value_21_)
___DEF_P_HLBL(___L2_u_23_set_2d_symbol_2d_value_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_set_2d_symbol_2d_value_21_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_set_2d_symbol_2d_value_21_)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R2)
   ___ADJFP(8)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_set_2d_symbol_2d_value_21_)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(11),___L_user_2d_var)
___DEF_SLBL(2,___L2_u_23_set_2d_symbol_2d_value_21_)
   ___GLOBALVARSET(___R1,___STK(-6))
   ___SET_R1(___VOID)
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_make_2d_rec
#undef ___PH_LBL0
#define ___PH_LBL0 357
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_make_2d_rec)
___DEF_P_HLBL(___L1_make_2d_rec)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_make_2d_rec)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_make_2d_rec)
   ___BEGIN_ALLOC_STRUCTURE(2UL)
   ___ADD_STRUCTURE_ELEM(0,___GLO__23__23_type_2d_1_2d_rec)
   ___ADD_STRUCTURE_ELEM(1,___R1)
   ___END_ALLOC_STRUCTURE(2)
   ___SET_R1(___GET_STRUCTURE(2))
   ___CHECK_HEAP(1,4096)
___DEF_SLBL(1,___L1_make_2d_rec)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_rec_2d_copy
#undef ___PH_LBL0
#define ___PH_LBL0 360
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_rec_2d_copy)
___DEF_P_HLBL(___L1_rec_2d_copy)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_rec_2d_copy)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_rec_2d_copy)
   ___POLL(1)
___DEF_SLBL(1,___L1_rec_2d_copy)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),131,___G__23__23_structure_2d_copy)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_rec_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 363
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_rec_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_rec_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_rec_3f_)
   ___SET_R2(___TYPEID(___GLO__23__23_type_2d_1_2d_rec))
   ___SET_R1(___BOOLEAN(___STRUCTUREDIOP(___R1,___R2)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_rec_2d_fields
#undef ___PH_LBL0
#define ___PH_LBL0 365
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_rec_2d_fields)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_rec_2d_fields)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_rec_2d_fields)
   ___SET_R1(___UNCHECKEDSTRUCTUREREF(___R1,___FIX(1L),___GLO__23__23_type_2d_1_2d_rec,___LBL(0)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_rec_2d_fields_2d_set_21_
#undef ___PH_LBL0
#define ___PH_LBL0 367
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_rec_2d_fields_2d_set_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_rec_2d_fields_2d_set_21_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_rec_2d_fields_2d_set_21_)
   ___UNCHECKEDSTRUCTURESET(___R1,___R2,___FIX(1L),___GLO__23__23_type_2d_1_2d_rec,___LBL(0))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_rec_2d_fields_2d_set
#undef ___PH_LBL0
#define ___PH_LBL0 369
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_rec_2d_fields_2d_set)
___DEF_P_HLBL(___L1_rec_2d_fields_2d_set)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_rec_2d_fields_2d_set)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_rec_2d_fields_2d_set)
   ___SET_STK(1,___R1)
   ___SET_STK(2,___R2)
   ___SET_R3(___LBL(0))
   ___SET_R2(___GLO__23__23_type_2d_1_2d_rec)
   ___SET_R1(___FIX(1L))
   ___ADJFP(2)
   ___POLL(1)
___DEF_SLBL(1,___L1_rec_2d_fields_2d_set)
   ___JUMPGLONOTSAFE(___SET_NARGS(5),112,___G__23__23_direct_2d_structure_2d_set)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_record_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 372
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_record_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_record_3f_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_record_3f_)
   ___SET_R2(___TYPEID(___GLO__23__23_type_2d_1_2d_rec))
   ___SET_R1(___BOOLEAN(___STRUCTUREDIOP(___R1,___R2)))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_record
#undef ___PH_LBL0
#define ___PH_LBL0 374
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_record)
___DEF_P_HLBL(___L1_u_23__25_record)
___DEF_P_HLBL(___L2_u_23__25_record)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_record)
   ___IF_NARGS_EQ(0,___SET_R1(___NUL))
   ___GET_REST(0,0,0,0)
___DEF_GLBL(___L_u_23__25_record)
   ___SET_STK(1,___R0)
   ___SET_R0(___LBL(1))
   ___ADJFP(4)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_list_2d__3e_vector)
___DEF_SLBL(1,___L1_u_23__25_record)
   ___BEGIN_ALLOC_STRUCTURE(2UL)
   ___ADD_STRUCTURE_ELEM(0,___GLO__23__23_type_2d_1_2d_rec)
   ___ADD_STRUCTURE_ELEM(1,___R1)
   ___END_ALLOC_STRUCTURE(2)
   ___SET_R1(___GET_STRUCTURE(2))
   ___ADJFP(-3)
   ___CHECK_HEAP(2,4096)
___DEF_SLBL(2,___L2_u_23__25_record)
   ___ADJFP(-1)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_record_3f_
#undef ___PH_LBL0
#define ___PH_LBL0 378
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_record_3f_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_record_3f_)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23__25_record_3f_)
   ___SET_R3(___TYPEID(___GLO__23__23_type_2d_1_2d_rec))
   ___IF(___NOT(___STRUCTUREDIOP(___R1,___R3)))
   ___GOTO(___L1_u_23__25_record_3f_)
   ___END_IF
   ___SET_R1(___UNCHECKEDSTRUCTUREREF(___R1,___FIX(1L),___GLO__23__23_type_2d_1_2d_rec,___PRC(365)))
   ___SET_R1(___VECTORREF(___R1,___FIX(0L)))
   ___SET_R1(___BOOLEAN(___EQP(___R1,___R2)))
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_u_23__25_record_3f_)
   ___SET_R1(___FAL)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_record_2d_ref
#undef ___PH_LBL0
#define ___PH_LBL0 380
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_record_2d_ref)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_record_2d_ref)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23__25_record_2d_ref)
   ___SET_R1(___UNCHECKEDSTRUCTUREREF(___R1,___FIX(1L),___GLO__23__23_type_2d_1_2d_rec,___PRC(365)))
   ___SET_R1(___VECTORREF(___R1,___R2))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_record_2d_set_21_
#undef ___PH_LBL0
#define ___PH_LBL0 382
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_record_2d_set_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_record_2d_set_21_)
   ___IF_NARGS_EQ(3,___NOTHING)
   ___WRONG_NARGS(0,3,0,0)
___DEF_GLBL(___L_u_23__25_record_2d_set_21_)
   ___SET_R1(___UNCHECKEDSTRUCTUREREF(___R1,___FIX(1L),___GLO__23__23_type_2d_1_2d_rec,___PRC(365)))
   ___VECTORSET(___R1,___R2,___R3)
   ___SET_R1(___VOID)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_port
#undef ___PH_LBL0
#define ___PH_LBL0 384
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1 ___D_R2
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1 ___R_R2
#undef ___PW_ALL
#define ___PW_ALL ___W_R1 ___W_R2
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_port)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_port)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_port)
   ___SET_R2(___VECTORLENGTH(___GLO_ports))
   ___IF(___NOT(___FIXNUMP(___R1)))
   ___GOTO(___L1_port)
   ___END_IF
   ___IF(___NOT(___FIXLE(___FIX(0L),___R1)))
   ___GOTO(___L1_port)
   ___END_IF
   ___IF(___NOT(___FIXLT(___R1,___R2)))
   ___GOTO(___L1_port)
   ___END_IF
   ___SET_R1(___VECTORREF(___GLO_ports,___R1))
   ___JUMPRET(___R0)
___DEF_GLBL(___L1_port)
   ___SET_R1(___FAL)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_read
#undef ___PH_LBL0
#define ___PH_LBL0 386
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_read)
___DEF_P_HLBL(___L1_u_23__25_read)
___DEF_P_HLBL(___L2_u_23__25_read)
___DEF_P_HLBL(___L3_u_23__25_read)
___DEF_P_HLBL(___L4_u_23__25_read)
___DEF_P_HLBL(___L5_u_23__25_read)
___DEF_P_HLBL(___L6_u_23__25_read)
___DEF_P_HLBL(___L7_u_23__25_read)
___DEF_P_HLBL(___L8_u_23__25_read)
___DEF_P_HLBL(___L9_u_23__25_read)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_read)
   ___IF_NARGS_EQ(4,___NOTHING)
   ___WRONG_NARGS(0,4,0,0)
___DEF_GLBL(___L_u_23__25_read)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___SET_R1(___STK(0))
   ___ADJFP(7)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__25_read)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(384),___L_port)
___DEF_SLBL(2,___L2_u_23__25_read)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23__25_read)
   ___END_IF
   ___SET_STK(-7,___R1)
   ___SET_R3(___STK(-3))
   ___SET_R2(___STK(-4))
   ___SET_R1(___STK(-5))
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(3),___PRC(302),___L_range_3f_)
___DEF_SLBL(3,___L3_u_23__25_read)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L14_u_23__25_read)
   ___END_IF
   ___IF(___NOT(___FIXLE(___STK(-3),___FIX(1012L))))
   ___GOTO(___L13_u_23__25_read)
   ___END_IF
   ___MAKEU8VECTORSMALL1(___STK(-3))
   ___SET_R1(___GET_SMALL_ALLOC)
   ___CHECK_HEAP(4,4096)
___DEF_SLBL(4,___L4_u_23__25_read)
   ___GOTO(___L10_u_23__25_read)
___DEF_SLBL(5,___L5_u_23__25_read)
___DEF_GLBL(___L10_u_23__25_read)
   ___SET_STK(-2,___R1)
   ___SET_STK(5,___R1)
   ___SET_R3(___STK(-7))
   ___SET_R2(___STK(-3))
   ___SET_R1(___FIX(0L))
   ___SET_R0(___LBL(6))
   ___ADJFP(5)
   ___JUMPGLONOTSAFE(___SET_NARGS(4),165,___G_read_2d_subu8vector)
___DEF_SLBL(6,___L6_u_23__25_read)
   ___SET_STK(-11,___STK(-9))
   ___SET_STK(-9,___STK(-10))
   ___SET_STK(-10,___STK(-8))
   ___SET_R2(___R1)
   ___SET_R1(___STK(-6))
   ___SET_R3(___FIX(0L))
   ___SET_R0(___STK(-9))
   ___ADJFP(-10)
   ___POLL(7)
___DEF_SLBL(7,___L7_u_23__25_read)
   ___GOTO(___L12_u_23__25_read)
___DEF_GLBL(___L11_u_23__25_read)
   ___SET_R4(___U8VECTORREF(___R1,___R3))
   ___SET_R4(___FIXTOCHR(___R4))
   ___SET_STK(1,___FIXADD(___STK(0),___R3))
   ___STRINGSET(___STK(-1),___STK(1),___R4)
   ___SET_R3(___FIXADD(___R3,___FIX(1L)))
   ___POLL(8)
___DEF_SLBL(8,___L8_u_23__25_read)
___DEF_GLBL(___L12_u_23__25_read)
   ___IF(___NOT(___FIXEQ(___R3,___R2)))
   ___GOTO(___L11_u_23__25_read)
   ___END_IF
   ___SET_R1(___R2)
   ___ADJFP(-2)
   ___JUMPRET(___R0)
___DEF_GLBL(___L13_u_23__25_read)
   ___SET_R1(___STK(-3))
   ___SET_R0(___LBL(5))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_make_2d_u8vector)
___DEF_GLBL(___L14_u_23__25_read)
   ___SET_R3(___STK(-4))
   ___SET_R2(___STK(-5))
   ___SET_R1(___SYM__25_read)
   ___SET_R0(___STK(-6))
   ___POLL(9)
___DEF_SLBL(9,___L9_u_23__25_read)
   ___ADJFP(-8)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L15_u_23__25_read)
   ___SET_R1(___FIX(-9L))
   ___ADJFP(-8)
   ___JUMPRET(___STK(2))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_write
#undef ___PH_LBL0
#define ___PH_LBL0 397
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_write)
___DEF_P_HLBL(___L1_u_23__25_write)
___DEF_P_HLBL(___L2_u_23__25_write)
___DEF_P_HLBL(___L3_u_23__25_write)
___DEF_P_HLBL(___L4_u_23__25_write)
___DEF_P_HLBL(___L5_u_23__25_write)
___DEF_P_HLBL(___L6_u_23__25_write)
___DEF_P_HLBL(___L7_u_23__25_write)
___DEF_P_HLBL(___L8_u_23__25_write)
___DEF_P_HLBL(___L9_u_23__25_write)
___DEF_P_HLBL(___L10_u_23__25_write)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_write)
   ___IF_NARGS_EQ(4,___NOTHING)
   ___WRONG_NARGS(0,4,0,0)
___DEF_GLBL(___L_u_23__25_write)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_STK(4,___R3)
   ___SET_R1(___STK(0))
   ___ADJFP(7)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__25_write)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(384),___L_port)
___DEF_SLBL(2,___L2_u_23__25_write)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L16_u_23__25_write)
   ___END_IF
   ___SET_STK(-7,___R1)
   ___SET_R3(___STK(-3))
   ___SET_R2(___STK(-4))
   ___SET_R1(___STK(-5))
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(3),___PRC(302),___L_range_3f_)
___DEF_SLBL(3,___L3_u_23__25_write)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L15_u_23__25_write)
   ___END_IF
   ___IF(___NOT(___FIXLE(___STK(-3),___FIX(1012L))))
   ___GOTO(___L14_u_23__25_write)
   ___END_IF
   ___MAKEU8VECTORSMALL1(___STK(-3))
   ___SET_R1(___GET_SMALL_ALLOC)
   ___CHECK_HEAP(4,4096)
___DEF_SLBL(4,___L4_u_23__25_write)
   ___GOTO(___L11_u_23__25_write)
___DEF_SLBL(5,___L5_u_23__25_write)
___DEF_GLBL(___L11_u_23__25_write)
   ___SET_STK(-2,___R1)
   ___SET_STK(5,___STK(-5))
   ___SET_STK(6,___STK(-4))
   ___SET_R2(___R1)
   ___SET_R1(___STK(-3))
   ___SET_R3(___FIX(0L))
   ___SET_R0(___LBL(7))
   ___ADJFP(6)
   ___IF(___FIXEQ(___R3,___R1))
   ___GOTO(___L13_u_23__25_write)
   ___END_IF
___DEF_GLBL(___L12_u_23__25_write)
   ___SET_R4(___FIXADD(___STK(0),___R3))
   ___SET_R4(___STRINGREF(___STK(-1),___R4))
   ___SET_R4(___FIXFROMCHR(___R4))
   ___U8VECTORSET(___R2,___R3,___R4)
   ___SET_R3(___FIXADD(___R3,___FIX(1L)))
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23__25_write)
   ___IF(___NOT(___FIXEQ(___R3,___R1)))
   ___GOTO(___L12_u_23__25_write)
   ___END_IF
___DEF_GLBL(___L13_u_23__25_write)
   ___SET_R1(___VOID)
   ___ADJFP(-2)
   ___JUMPRET(___R0)
___DEF_SLBL(7,___L7_u_23__25_write)
   ___SET_STK(-3,___STK(-6))
   ___SET_R3(___STK(-11))
   ___SET_R2(___STK(-7))
   ___SET_R1(___FIX(0L))
   ___SET_R0(___LBL(8))
   ___ADJFP(-3)
   ___JUMPGLONOTSAFE(___SET_NARGS(4),187,___G_write_2d_subu8vector)
___DEF_SLBL(8,___L8_u_23__25_write)
   ___SET_R1(___STK(-7))
   ___SET_R0(___LBL(9))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),151,___G_force_2d_output)
___DEF_SLBL(9,___L9_u_23__25_write)
   ___SET_R1(___STK(-3))
   ___ADJFP(-8)
   ___JUMPRET(___STK(2))
___DEF_GLBL(___L14_u_23__25_write)
   ___SET_R1(___STK(-3))
   ___SET_R0(___LBL(5))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_make_2d_u8vector)
___DEF_GLBL(___L15_u_23__25_write)
   ___SET_R3(___STK(-4))
   ___SET_R2(___STK(-5))
   ___SET_R1(___SYM__25_write)
   ___SET_R0(___STK(-6))
   ___POLL(10)
___DEF_SLBL(10,___L10_u_23__25_write)
   ___ADJFP(-8)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___DEF_GLBL(___L16_u_23__25_write)
   ___SET_R1(___FIX(-9L))
   ___ADJFP(-8)
   ___JUMPRET(___STK(2))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_open
#undef ___PH_LBL0
#define ___PH_LBL0 409
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_open)
___DEF_P_HLBL(___L1_u_23__25_open)
___DEF_P_HLBL(___L2_u_23__25_open)
___DEF_P_HLBL(___L3_u_23__25_open)
___DEF_P_HLBL(___L4_u_23__25_open)
___DEF_P_HLBL(___L5_u_23__25_open)
___DEF_P_HLBL(___L6_u_23__25_open)
___DEF_P_HLBL(___L7_u_23__25_open)
___DEF_P_HLBL(___L8_u_23__25_open)
___DEF_P_HLBL(___L9_u_23__25_open)
___DEF_P_HLBL(___L10_u_23__25_open)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_open)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23__25_open)
   ___SET_STK(1,___LBL(10))
   ___SET_STK(2,___ALLOC_CLO(2UL))
   ___BEGIN_SETUP_CLO(2,___STK(2),3)
   ___ADD_CLO_ELEM(0,___R2)
   ___ADD_CLO_ELEM(1,___R1)
   ___END_SETUP_CLO(2)
   ___SET_R2(___STK(2))
   ___SET_R1(___STK(1))
   ___ADJFP(2)
   ___CHECK_HEAP(1,4096)
___DEF_SLBL(1,___L1_u_23__25_open)
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23__25_open)
   ___ADJFP(-2)
   ___JUMPGLONOTSAFE(___SET_NARGS(2),185,___G_with_2d_exception_2d_catcher)
___DEF_SLBL(3,___L3_u_23__25_open)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(3,0,0,0)
   ___SET_R1(___VECTORLENGTH(___GLO_ports))
   ___SET_R3(___CLO(___R4,1))
   ___IF(___EQP(___R3,___FIX(0L)))
   ___GOTO(___L13_u_23__25_open)
   ___END_IF
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_R0(___CLO(___R4,1))
   ___ADJFP(2)
   ___IF(___NOT(___EQP(___R0,___FIX(2L))))
   ___GOTO(___L11_u_23__25_open)
   ___END_IF
   ___SET_R1(___FIX(493L))
   ___GOTO(___L12_u_23__25_open)
___DEF_GLBL(___L11_u_23__25_open)
   ___SET_R1(___FIX(438L))
___DEF_GLBL(___L12_u_23__25_open)
   ___SET_R0(___CLO(___R4,2))
   ___BEGIN_ALLOC_LIST(4UL,___R1)
   ___ADD_LIST_ELEM(1,___KEY_permissions)
   ___ADD_LIST_ELEM(2,___R0)
   ___ADD_LIST_ELEM(3,___KEY_path)
   ___END_ALLOC_LIST(4)
   ___SET_R1(___GET_LIST(4))
   ___SET_R0(___LBL(5))
   ___ADJFP(6)
   ___CHECK_HEAP(4,4096)
___DEF_SLBL(4,___L4_u_23__25_open)
   ___JUMPPRM(___SET_NARGS(1),___PRM_open_2d_output_2d_file)
___DEF_SLBL(5,___L5_u_23__25_open)
   ___SET_STK(-5,___R1)
   ___SET_R1(___GLO_ports)
   ___SET_R0(___LBL(6))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_vector_2d__3e_list)
___DEF_SLBL(6,___L6_u_23__25_open)
   ___SET_R2(___CONS(___STK(-5),___NUL))
   ___SET_R0(___LBL(8))
   ___CHECK_HEAP(7,4096)
___DEF_SLBL(7,___L7_u_23__25_open)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_append)
___DEF_SLBL(8,___L8_u_23__25_open)
   ___SET_R0(___LBL(9))
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_list_2d__3e_vector)
___DEF_SLBL(9,___L9_u_23__25_open)
   ___SET_GLO(15,___G_ports,___R1)
   ___SET_R1(___STK(-6))
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L13_u_23__25_open)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_R1(___CLO(___R4,2))
   ___SET_R0(___LBL(5))
   ___ADJFP(8)
   ___JUMPPRM(___SET_NARGS(1),___PRM_open_2d_input_2d_file)
___DEF_SLBL(10,___L10_u_23__25_open)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(10,1,0,0)
   ___SET_R1(___FIX(-2L))
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_close
#undef ___PH_LBL0
#define ___PH_LBL0 421
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_close)
___DEF_P_HLBL(___L1_u_23__25_close)
___DEF_P_HLBL(___L2_u_23__25_close)
___DEF_P_HLBL(___L3_u_23__25_close)
___DEF_P_HLBL(___L4_u_23__25_close)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_close)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23__25_close)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___ADJFP(8)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__25_close)
   ___SET_R0(___LBL(2))
   ___JUMPINT(___SET_NARGS(1),___PRC(384),___L_port)
___DEF_SLBL(2,___L2_u_23__25_close)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L5_u_23__25_close)
   ___END_IF
   ___SET_R1(___STK(-6))
   ___SET_R0(___LBL(3))
   ___JUMPINT(___SET_NARGS(1),___PRC(384),___L_port)
___DEF_SLBL(3,___L3_u_23__25_close)
   ___SET_R0(___LBL(4))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),142,___G_close_2d_port)
___DEF_SLBL(4,___L4_u_23__25_close)
   ___VECTORSET(___GLO_ports,___STK(-6),___FAL)
   ___SET_R1(___FIX(0L))
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___DEF_GLBL(___L5_u_23__25_close)
   ___SET_R1(___FIX(-9L))
   ___ADJFP(-8)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_exit
#undef ___PH_LBL0
#define ___PH_LBL0 427
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R4
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_exit)
___DEF_P_HLBL(___L1_u_23__25_exit)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_exit)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23__25_exit)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__25_exit)
   ___JUMPGLONOTSAFE(___SET_NARGS(1),113,___G__23__23_exit)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_clock
#undef ___PH_LBL0
#define ___PH_LBL0 430
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R4 ___D_F64(___F64V1) ___D_F64(___F64V2)
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_clock)
___DEF_P_HLBL(___L1_u_23__25_clock)
___DEF_P_HLBL(___L2_u_23__25_clock)
___DEF_P_HLBL(___L3_u_23__25_clock)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_clock)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(0,0,0,0)
___DEF_GLBL(___L_u_23__25_clock)
   ___SET_STK(1,___R0)
   ___ADJFP(4)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23__25_clock)
   ___SET_R0(___LBL(2))
   ___JUMPGLONOTSAFE(___SET_NARGS(0),144,___G_current_2d_time)
___DEF_SLBL(2,___L2_u_23__25_clock)
   ___SET_R0(___LBL(3))
   ___JUMPGLONOTSAFE(___SET_NARGS(1),173,___G_time_2d__3e_seconds)
___DEF_SLBL(3,___L3_u_23__25_clock)
   ___SET_F64(___F64V1,___F64UNBOX(___R1))
   ___SET_F64(___F64V2,___F64MUL(1000000000.,___F64V1))
   ___SET_R1(___F64TOFIX(___F64V2))
   ___ADJFP(-4)
   ___JUMPRET(___STK(1))
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_eof_2d_object
#undef ___PH_LBL0
#define ___PH_LBL0 435
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_eof_2d_object)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_eof_2d_object)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(0,0,0,0)
___DEF_GLBL(___L_u_23_eof_2d_object)
   ___SET_R1(___EOF)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_apply
#undef ___PH_LBL0
#define ___PH_LBL0 437
#undef ___PD_ALL
#define ___PD_ALL ___D_FP ___D_R0 ___D_R1 ___D_R2 ___D_R3
#undef ___PR_ALL
#define ___PR_ALL ___R_FP ___R_R0 ___R_R1 ___R_R2 ___R_R3
#undef ___PW_ALL
#define ___PW_ALL ___W_FP ___W_R0 ___W_R1 ___W_R2 ___W_R3
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_apply)
___DEF_P_HLBL(___L1_u_23_apply)
___DEF_P_HLBL(___L2_u_23_apply)
___DEF_P_HLBL(___L3_u_23_apply)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_apply)
   ___IF_NARGS_EQ(2,___NOTHING)
   ___WRONG_NARGS(0,2,0,0)
___DEF_GLBL(___L_u_23_apply)
   ___SET_STK(1,___R0)
   ___SET_STK(2,___R1)
   ___SET_STK(3,___R2)
   ___SET_R1(___R2)
   ___SET_R0(___LBL(1))
   ___ADJFP(8)
   ___JUMPPRM(___SET_NARGS(1),___PRM__23__23_list_3f_)
___DEF_SLBL(1,___L1_u_23_apply)
   ___IF(___NOT(___NOTFALSEP(___R1)))
   ___GOTO(___L4_u_23_apply)
   ___END_IF
   ___SET_R2(___STK(-5))
   ___SET_R1(___STK(-6))
   ___SET_R0(___STK(-7))
   ___POLL(2)
___DEF_SLBL(2,___L2_u_23_apply)
   ___ADJFP(-8)
   ___JUMPPRM(___SET_NARGS(2),___PRM__23__23_apply)
___DEF_GLBL(___L4_u_23_apply)
   ___SET_R3(___STK(-5))
   ___SET_R2(___STK(-6))
   ___SET_R1(___SYM_apply)
   ___SET_R0(___STK(-7))
   ___POLL(3)
___DEF_SLBL(3,___L3_u_23_apply)
   ___ADJFP(-8)
   ___JUMPINT(___SET_NARGS(3),___PRC(17),___L_trap)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_dynamic
#undef ___PH_LBL0
#define ___PH_LBL0 442
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_dynamic)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_dynamic)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(0,0,0,0)
___DEF_GLBL(___L_u_23__25_dynamic)
   ___SET_R1(___GLO_dynamic)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_thread
#undef ___PH_LBL0
#define ___PH_LBL0 444
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_thread)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_thread)
   ___IF_NARGS_EQ(0,___NOTHING)
   ___WRONG_NARGS(0,0,0,0)
___DEF_GLBL(___L_u_23__25_thread)
   ___SET_R1(___FAL)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23__25_set_2d_dynamic_21_
#undef ___PH_LBL0
#define ___PH_LBL0 446
#undef ___PD_ALL
#define ___PD_ALL ___D_R0 ___D_R1
#undef ___PR_ALL
#define ___PR_ALL ___R_R0 ___R_R1
#undef ___PW_ALL
#define ___PW_ALL ___W_R1
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23__25_set_2d_dynamic_21_)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23__25_set_2d_dynamic_21_)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23__25_set_2d_dynamic_21_)
   ___SET_GLO(4,___G_dynamic,___R1)
   ___SET_R1(___VOID)
   ___JUMPRET(___R0)
___END_P_SW
___END_P_COD

#undef ___PH_PROC
#define ___PH_PROC ___H_u_23_call_2f_cc
#undef ___PH_LBL0
#define ___PH_LBL0 448
#undef ___PD_ALL
#define ___PD_ALL ___D_HEAP ___D_FP ___D_R1 ___D_R2 ___D_R3 ___D_R4 ___D_F64(___F64V1) ___D_F64(___F64V2) \
 ___D_F64(___F64V3)
#undef ___PR_ALL
#define ___PR_ALL ___R_HEAP ___R_FP ___R_R1 ___R_R2 ___R_R3 ___R_R4
#undef ___PW_ALL
#define ___PW_ALL ___W_HEAP ___W_FP ___W_R1 ___W_R2 ___W_R3 ___W_R4
___BEGIN_P_COD
___BEGIN_P_HLBL
___DEF_P_HLBL_INTRO
___DEF_P_HLBL(___L0_u_23_call_2f_cc)
___DEF_P_HLBL(___L1_u_23_call_2f_cc)
___DEF_P_HLBL(___L2_u_23_call_2f_cc)
___DEF_P_HLBL(___L3_u_23_call_2f_cc)
___DEF_P_HLBL(___L4_u_23_call_2f_cc)
___DEF_P_HLBL(___L5_u_23_call_2f_cc)
___DEF_P_HLBL(___L6_u_23_call_2f_cc)
___END_P_HLBL
___BEGIN_P_SW
___DEF_SLBL(0,___L0_u_23_call_2f_cc)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(0,1,0,0)
___DEF_GLBL(___L_u_23_call_2f_cc)
   ___SET_STK(1,___GLO_dynamic)
   ___SET_STK(2,___R1)
   ___SET_R1(___LBL(2))
   ___SET_R3(___STK(1))
   ___SET_R2(___STK(2))
   ___ADJFP(2)
   ___POLL(1)
___DEF_SLBL(1,___L1_u_23_call_2f_cc)
   ___ADJFP(-2)
   ___JUMPPRM(___SET_NARGS(3),___PRM__23__23_call_2d_with_2d_current_2d_continuation)
___DEF_SLBL(2,___L2_u_23_call_2f_cc)
   ___IF_NARGS_EQ(3,___NOTHING)
   ___WRONG_NARGS(2,3,0,0)
   ___SET_STK(1,___ALLOC_CLO(2UL))
   ___BEGIN_SETUP_CLO(2,___STK(1),5)
   ___ADD_CLO_ELEM(0,___R1)
   ___ADD_CLO_ELEM(1,___R3)
   ___END_SETUP_CLO(2)
   ___SET_R1(___STK(1))
   ___ADJFP(1)
   ___CHECK_HEAP(3,4096)
___DEF_SLBL(3,___L3_u_23_call_2f_cc)
   ___POLL(4)
___DEF_SLBL(4,___L4_u_23_call_2f_cc)
   ___ADJFP(-1)
   ___JUMPGENNOTSAFE(___SET_NARGS(1),___R2)
___DEF_SLBL(5,___L5_u_23_call_2f_cc)
   ___IF_NARGS_EQ(1,___NOTHING)
   ___WRONG_NARGS(5,1,0,0)
   ___SET_GLO(4,___G_dynamic,___CLO(___R4,2))
   ___POLL(6)
___DEF_SLBL(6,___L6_u_23_call_2f_cc)
   ___JUMPGENNOTSAFE(___SET_NARGS(1),___CLO(___R4,1))
___END_P_SW
___END_P_COD

___END_M_SW
___END_M_COD

___BEGIN_LBL
 ___DEF_LBL_INTRO(___H_shim_23_,___REF_SYM(54,___S_shim_23_),___REF_FAL,7,0)
,___DEF_LBL_PROC(___H_shim_23_,0,-1)
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_shim_23_,___IFD(___RETI,1,0,0x3f1L))
,___DEF_LBL_INTRO(___H_bound_3f_,___REF_SYM(19,___S_bound_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_bound_3f_,1,-1)
,___DEF_LBL_INTRO(___H_user_2d_var,___REF_SYM(120,___S_user_2d_var),___REF_FAL,5,0)
,___DEF_LBL_PROC(___H_user_2d_var,1,-1)
,___DEF_LBL_RET(___H_user_2d_var,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_user_2d_var,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_user_2d_var,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_user_2d_var,___IFD(___RETI,4,4,0x3f0L))
,___DEF_LBL_INTRO(___H_trap,___REF_SYM(60,___S_trap),___REF_FAL,11,0)
,___DEF_LBL_PROC(___H_trap,3,-1)
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,8,0,0x3f0fL))
,___DEF_LBL_RET(___H_trap,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_trap,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_trap,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,4,4,0x3f0L))
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_PROC(___H_trap,0,3)
,___DEF_LBL_RET(___H_trap,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_with_2d_traps,___REF_SYM(121,___S_with_2d_traps),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_with_2d_traps,1,-1)
,___DEF_LBL_RET(___H_with_2d_traps,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_translate,___REF_SYM(59,___S_translate),___REF_FAL,46,0)
,___DEF_LBL_PROC(___H_translate,1,-1)
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x5L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_PROC(___H_translate,0,3)
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_PROC(___H_translate,0,1)
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,4,4,0x3f0L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,4,4,0x3f0L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x5L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x5L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,8,8,0x3f04L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x5L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,8,8,0x3f04L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x5L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_translate,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_INTRO(___H_fix_3f_,___REF_SYM(24,___S_fix_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_fix_3f_,1,-1)
,___DEF_LBL_INTRO(___H__2d__3e_fl,___REF_SYM(6,___S__2d__3e_fl),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H__2d__3e_fl,1,-1)
,___DEF_LBL_RET(___H__2d__3e_fl,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_num_3f_,___REF_SYM(36,___S_num_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_num_3f_,1,-1)
,___DEF_LBL_INTRO(___H_op_2b_,___REF_SYM(38,___S_op_2b_),___REF_FAL,6,0)
,___DEF_LBL_PROC(___H_op_2b_,2,-1)
,___DEF_LBL_RET(___H_op_2b_,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_op_2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23__2b_,___REF_SYM(76,___S_u_23__2b_),___REF_FAL,11,0)
,___DEF_LBL_PROC(___H_u_23__2b_,3,-1)
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2b_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_INTRO(___H_op_2d_,___REF_SYM(39,___S_op_2d_),___REF_FAL,6,0)
,___DEF_LBL_PROC(___H_op_2d_,2,-1)
,___DEF_LBL_RET(___H_op_2d_,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_op_2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23__2d_,___REF_SYM(77,___S_u_23__2d_),___REF_FAL,12,0)
,___DEF_LBL_PROC(___H_u_23__2d_,3,-1)
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2d_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_INTRO(___H_op_2a_,___REF_SYM(37,___S_op_2a_),___REF_FAL,6,0)
,___DEF_LBL_PROC(___H_op_2a_,2,-1)
,___DEF_LBL_RET(___H_op_2a_,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_op_2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_op_2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23__2a_,___REF_SYM(75,___S_u_23__2a_),___REF_FAL,11,0)
,___DEF_LBL_PROC(___H_u_23__2a_,3,-1)
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2a_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_INTRO(___H_fxdiv,___REF_SYM(31,___S_fxdiv),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_fxdiv,2,-1)
,___DEF_LBL_INTRO(___H_u_23__2f_,___REF_SYM(78,___S_u_23__2f_),___REF_FAL,15,0)
,___DEF_LBL_PROC(___H_u_23__2f_,3,-1)
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__2f_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_INTRO(___H_u_23__3d_,___REF_SYM(81,___S_u_23__3d_),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__3d_,3,-1)
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETN,5,0,0xdL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3d_,___IFD(___RETI,8,0,0x3f07L))
,___DEF_LBL_INTRO(___H_u_23__3c_,___REF_SYM(79,___S_u_23__3c_),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__3c_,3,-1)
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETN,5,0,0xdL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c_,___IFD(___RETI,8,0,0x3f07L))
,___DEF_LBL_INTRO(___H_u_23__3e_,___REF_SYM(82,___S_u_23__3e_),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__3e_,3,-1)
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETN,5,0,0xdL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e_,___IFD(___RETI,8,0,0x3f07L))
,___DEF_LBL_INTRO(___H_u_23__3c__3d_,___REF_SYM(80,___S_u_23__3c__3d_),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__3c__3d_,3,-1)
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETN,5,0,0xdL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3c__3d_,___IFD(___RETI,8,0,0x3f07L))
,___DEF_LBL_INTRO(___H_u_23__3e__3d_,___REF_SYM(83,___S_u_23__3e__3d_),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__3e__3d_,3,-1)
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETN,5,0,0xdL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23__3e__3d_,___IFD(___RETI,8,0,0x3f07L))
,___DEF_LBL_INTRO(___H_u_23_bitwise_2d_and,___REF_SYM(85,___S_u_23_bitwise_2d_and),___REF_FAL,9,0)
,___DEF_LBL_PROC(___H_u_23_bitwise_2d_and,3,-1)
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETI,8,0,0x3f0fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETN,5,0,0x9L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_and,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_INTRO(___H_u_23_bitwise_2d_or,___REF_SYM(86,___S_u_23_bitwise_2d_or),___REF_FAL,9,0)
,___DEF_LBL_PROC(___H_u_23_bitwise_2d_or,3,-1)
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETI,8,0,0x3f0fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETN,5,0,0x9L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_or,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_INTRO(___H_u_23_bitwise_2d_xor,___REF_SYM(87,___S_u_23_bitwise_2d_xor),___REF_FAL,9,0)
,___DEF_LBL_PROC(___H_u_23_bitwise_2d_xor,3,-1)
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETI,8,0,0x3f0fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETN,5,0,0xfL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETN,5,0,0x9L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23_bitwise_2d_xor,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_INTRO(___H_u_23_quotient,___REF_SYM(102,___S_u_23_quotient),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_quotient,2,-1)
,___DEF_LBL_RET(___H_u_23_quotient,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_quotient,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_INTRO(___H_u_23_remainder,___REF_SYM(104,___S_u_23_remainder),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_remainder,2,-1)
,___DEF_LBL_RET(___H_u_23_remainder,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_shift_2d_left,___REF_SYM(106,___S_u_23_shift_2d_left),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_shift_2d_left,2,-1)
,___DEF_LBL_RET(___H_u_23_shift_2d_left,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_shift_2d_right,___REF_SYM(107,___S_u_23_shift_2d_right),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_shift_2d_right,2,-1)
,___DEF_LBL_RET(___H_u_23_shift_2d_right,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_wrap_2b_,___REF_SYM(116,___S_u_23_wrap_2b_),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_wrap_2b_,2,-1)
,___DEF_LBL_RET(___H_u_23_wrap_2b_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_wrap_2d_,___REF_SYM(117,___S_u_23_wrap_2d_),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_wrap_2d_,2,-1)
,___DEF_LBL_RET(___H_u_23_wrap_2d_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_wrap_2a_,___REF_SYM(115,___S_u_23_wrap_2a_),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_wrap_2a_,2,-1)
,___DEF_LBL_RET(___H_u_23_wrap_2a_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_fixnum_3f_,___REF_SYM(93,___S_u_23_fixnum_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23_fixnum_3f_,1,-1)
,___DEF_LBL_INTRO(___H_u_23_flonum_3f_,___REF_SYM(98,___S_u_23_flonum_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23_flonum_3f_,1,-1)
,___DEF_LBL_INTRO(___H_u_23_fixnum_2d__3e_flonum,___REF_SYM(92,___S_u_23_fixnum_2d__3e_flonum),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_fixnum_2d__3e_flonum,1,-1)
,___DEF_LBL_RET(___H_u_23_fixnum_2d__3e_flonum,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_fixnum_2d__3e_flonum,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_flonum_2d__3e_fixnum,___REF_SYM(95,___S_u_23_flonum_2d__3e_fixnum),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_flonum_2d__3e_fixnum,1,-1)
,___DEF_LBL_RET(___H_u_23_flonum_2d__3e_fixnum,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_flsqrt,___REF_SYM(99,___S_u_23_flsqrt),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_flsqrt,1,-1)
,___DEF_LBL_RET(___H_u_23_flsqrt,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_flsqrt,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_flfloor,___REF_SYM(94,___S_u_23_flfloor),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_flfloor,1,-1)
,___DEF_LBL_RET(___H_u_23_flfloor,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_flfloor,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_flonum_2d_high,___REF_SYM(96,___S_u_23_flonum_2d_high),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_flonum_2d_high,1,-1)
,___DEF_LBL_RET(___H_u_23_flonum_2d_high,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_flonum_2d_high,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_flonum_2d_low,___REF_SYM(97,___S_u_23_flonum_2d_low),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_flonum_2d_low,1,-1)
,___DEF_LBL_RET(___H_u_23_flonum_2d_low,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_flonum_2d_low,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_make_2d_flonum,___REF_SYM(100,___S_u_23_make_2d_flonum),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_make_2d_flonum,2,-1)
,___DEF_LBL_RET(___H_u_23_make_2d_flonum,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_make_2d_flonum,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_index_3f_,___REF_SYM(32,___S_index_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_index_3f_,2,-1)
,___DEF_LBL_INTRO(___H_range_3f_,___REF_SYM(43,___S_range_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_range_3f_,3,-1)
,___DEF_LBL_INTRO(___H_u_23_byte_2d_ref,___REF_SYM(88,___S_u_23_byte_2d_ref),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_byte_2d_ref,2,-1)
,___DEF_LBL_RET(___H_u_23_byte_2d_ref,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_byte_2d_set_21_,___REF_SYM(89,___S_u_23_byte_2d_set_21_),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23_byte_2d_set_21_,3,-1)
,___DEF_LBL_RET(___H_u_23_byte_2d_set_21_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_make_2d_string,___REF_SYM(101,___S_u_23_make_2d_string),___REF_FAL,4,0)
,___DEF_LBL_PROC(___H_u_23_make_2d_string,2,-1)
,___DEF_LBL_RET(___H_u_23_make_2d_string,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_make_2d_string,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_make_2d_string,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_string_2d_copy_21_,___REF_SYM(108,___S_u_23_string_2d_copy_21_),___REF_FAL,6,0)
,___DEF_LBL_PROC(___H_u_23_string_2d_copy_21_,5,-1)
,___DEF_LBL_RET(___H_u_23_string_2d_copy_21_,___OFD(___RETI,12,2,0x3f03fL))
,___DEF_LBL_RET(___H_u_23_string_2d_copy_21_,___IFD(___RETN,9,2,0x3fL))
,___DEF_LBL_RET(___H_u_23_string_2d_copy_21_,___IFD(___RETN,9,2,0x3fL))
,___DEF_LBL_RET(___H_u_23_string_2d_copy_21_,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_RET(___H_u_23_string_2d_copy_21_,___IFD(___RETN,5,2,0x4L))
,___DEF_LBL_INTRO(___H_u_23_string_3d__3f_,___REF_SYM(110,___S_u_23_string_3d__3f_),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_string_3d__3f_,2,-1)
,___DEF_LBL_RET(___H_u_23_string_3d__3f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_string_3d__3f_,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_string_2d_hash,___REF_SYM(109,___S_u_23_string_2d_hash),___REF_FAL,4,0)
,___DEF_LBL_PROC(___H_u_23_string_2d_hash,1,-1)
,___DEF_LBL_RET(___H_u_23_string_2d_hash,___IFD(___RETI,1,4,0x3f1L))
,___DEF_LBL_RET(___H_u_23_string_2d_hash,___IFD(___RETI,1,4,0x3f1L))
,___DEF_LBL_RET(___H_u_23_string_2d_hash,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23__25_closure_2d_parts,___REF_SYM(63,___S_u_23__25_closure_2d_parts),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23__25_closure_2d_parts,1,-1)
,___DEF_LBL_RET(___H_u_23__25_closure_2d_parts,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_symbol_2d_name,___REF_SYM(113,___S_u_23_symbol_2d_name),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_symbol_2d_name,1,-1)
,___DEF_LBL_RET(___H_u_23_symbol_2d_name,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_RET(___H_u_23_symbol_2d_name,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23_symbol_2d_hash,___REF_SYM(112,___S_u_23_symbol_2d_hash),___REF_FAL,4,0)
,___DEF_LBL_PROC(___H_u_23_symbol_2d_hash,1,-1)
,___DEF_LBL_RET(___H_u_23_symbol_2d_hash,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_hash,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_hash,___IFD(___RETI,4,4,0x3f0L))
,___DEF_LBL_INTRO(___H_u_23_symbol_2d_bound_3f_,___REF_SYM(111,___S_u_23_symbol_2d_bound_3f_),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_symbol_2d_bound_3f_,1,-1)
,___DEF_LBL_RET(___H_u_23_symbol_2d_bound_3f_,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_bound_3f_,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_INTRO(___H_u_23_symbol_2d_value,___REF_SYM(114,___S_u_23_symbol_2d_value),___REF_FAL,5,0)
,___DEF_LBL_PROC(___H_u_23_symbol_2d_value,1,-1)
,___DEF_LBL_RET(___H_u_23_symbol_2d_value,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_value,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_value,___IFD(___RETI,8,8,0x3f00L))
,___DEF_LBL_RET(___H_u_23_symbol_2d_value,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_INTRO(___H_u_23_set_2d_symbol_2d_value_21_,___REF_SYM(105,___S_u_23_set_2d_symbol_2d_value_21_),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23_set_2d_symbol_2d_value_21_,2,-1)
,___DEF_LBL_RET(___H_u_23_set_2d_symbol_2d_value_21_,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23_set_2d_symbol_2d_value_21_,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_INTRO(___H_make_2d_rec,___REF_SYM(34,___S_make_2d_rec),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_make_2d_rec,1,-1)
,___DEF_LBL_RET(___H_make_2d_rec,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_rec_2d_copy,___REF_SYM(45,___S_rec_2d_copy),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_rec_2d_copy,1,-1)
,___DEF_LBL_RET(___H_rec_2d_copy,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_rec_3f_,___REF_SYM(49,___S_rec_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_rec_3f_,1,-1)
,___DEF_LBL_INTRO(___H_rec_2d_fields,___REF_SYM(46,___S_rec_2d_fields),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_rec_2d_fields,1,-1)
,___DEF_LBL_INTRO(___H_rec_2d_fields_2d_set_21_,___REF_SYM(48,___S_rec_2d_fields_2d_set_21_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_rec_2d_fields_2d_set_21_,2,-1)
,___DEF_LBL_INTRO(___H_rec_2d_fields_2d_set,___REF_SYM(47,___S_rec_2d_fields_2d_set),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_rec_2d_fields_2d_set,2,-1)
,___DEF_LBL_RET(___H_rec_2d_fields_2d_set,___IFD(___RETI,2,4,0x3f3L))
,___DEF_LBL_INTRO(___H_u_23_record_3f_,___REF_SYM(103,___S_u_23_record_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23_record_3f_,1,-1)
,___DEF_LBL_INTRO(___H_u_23__25_record,___REF_SYM(68,___S_u_23__25_record),___REF_FAL,3,0)
,___DEF_LBL_PROC(___H_u_23__25_record,1,-1)
,___DEF_LBL_RET(___H_u_23__25_record,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_u_23__25_record,___IFD(___RETI,1,0,0x3f1L))
,___DEF_LBL_INTRO(___H_u_23__25_record_3f_,___REF_SYM(71,___S_u_23__25_record_3f_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_record_3f_,2,-1)
,___DEF_LBL_INTRO(___H_u_23__25_record_2d_ref,___REF_SYM(69,___S_u_23__25_record_2d_ref),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_record_2d_ref,2,-1)
,___DEF_LBL_INTRO(___H_u_23__25_record_2d_set_21_,___REF_SYM(70,___S_u_23__25_record_2d_set_21_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_record_2d_set_21_,3,-1)
,___DEF_LBL_INTRO(___H_port,___REF_SYM(41,___S_port),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_port,1,-1)
,___DEF_LBL_INTRO(___H_u_23__25_read,___REF_SYM(67,___S_u_23__25_read),___REF_FAL,10,0)
,___DEF_LBL_PROC(___H_u_23__25_read,4,-1)
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETI,8,1,0x3f1eL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETN,5,1,0x1eL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETN,5,1,0x1fL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETI,8,1,0x3f1fL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETN,5,1,0x1fL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETN,9,1,0x2eL))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETI,2,4,0x3f3L))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETI,2,4,0x3f3L))
,___DEF_LBL_RET(___H_u_23__25_read,___IFD(___RETI,8,8,0x3f00L))
,___DEF_LBL_INTRO(___H_u_23__25_write,___REF_SYM(74,___S_u_23__25_write),___REF_FAL,11,0)
,___DEF_LBL_PROC(___H_u_23__25_write,4,-1)
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETI,8,1,0x3f1eL))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,5,1,0x1eL))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,5,1,0x1fL))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETI,8,1,0x3f1fL))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,5,1,0x1fL))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETI,2,4,0x3f3L))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,9,1,0x33L))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,5,1,0x13L))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETN,5,1,0x12L))
,___DEF_LBL_RET(___H_u_23__25_write,___IFD(___RETI,8,8,0x3f00L))
,___DEF_LBL_INTRO(___H_u_23__25_open,___REF_SYM(66,___S_u_23__25_open),___REF_FAL,11,0)
,___DEF_LBL_PROC(___H_u_23__25_open,2,-1)
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETI,2,4,0x3f1L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETI,2,4,0x3f1L))
,___DEF_LBL_PROC(___H_u_23__25_open,0,2)
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__25_open,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_PROC(___H_u_23__25_open,1,-1)
,___DEF_LBL_INTRO(___H_u_23__25_close,___REF_SYM(62,___S_u_23__25_close),___REF_FAL,5,0)
,___DEF_LBL_PROC(___H_u_23__25_close,1,-1)
,___DEF_LBL_RET(___H_u_23__25_close,___IFD(___RETI,8,0,0x3f03L))
,___DEF_LBL_RET(___H_u_23__25_close,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__25_close,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_RET(___H_u_23__25_close,___IFD(___RETN,5,0,0x3L))
,___DEF_LBL_INTRO(___H_u_23__25_exit,___REF_SYM(65,___S_u_23__25_exit),___REF_FAL,2,0)
,___DEF_LBL_PROC(___H_u_23__25_exit,1,-1)
,___DEF_LBL_RET(___H_u_23__25_exit,___IFD(___RETI,0,0,0x3fL))
,___DEF_LBL_INTRO(___H_u_23__25_clock,___REF_SYM(61,___S_u_23__25_clock),___REF_FAL,4,0)
,___DEF_LBL_PROC(___H_u_23__25_clock,0,-1)
,___DEF_LBL_RET(___H_u_23__25_clock,___IFD(___RETI,4,0,0x3f1L))
,___DEF_LBL_RET(___H_u_23__25_clock,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_RET(___H_u_23__25_clock,___IFD(___RETN,1,0,0x1L))
,___DEF_LBL_INTRO(___H_u_23_eof_2d_object,___REF_SYM(91,___S_u_23_eof_2d_object),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23_eof_2d_object,0,-1)
,___DEF_LBL_INTRO(___H_u_23_apply,___REF_SYM(84,___S_u_23_apply),___REF_FAL,4,0)
,___DEF_LBL_PROC(___H_u_23_apply,2,-1)
,___DEF_LBL_RET(___H_u_23_apply,___IFD(___RETN,5,0,0x7L))
,___DEF_LBL_RET(___H_u_23_apply,___IFD(___RETI,8,8,0x3f00L))
,___DEF_LBL_RET(___H_u_23_apply,___IFD(___RETI,8,8,0x3f00L))
,___DEF_LBL_INTRO(___H_u_23__25_dynamic,___REF_SYM(64,___S_u_23__25_dynamic),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_dynamic,0,-1)
,___DEF_LBL_INTRO(___H_u_23__25_thread,___REF_SYM(73,___S_u_23__25_thread),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_thread,0,-1)
,___DEF_LBL_INTRO(___H_u_23__25_set_2d_dynamic_21_,___REF_SYM(72,___S_u_23__25_set_2d_dynamic_21_),___REF_FAL,1,0)
,___DEF_LBL_PROC(___H_u_23__25_set_2d_dynamic_21_,1,-1)
,___DEF_LBL_INTRO(___H_u_23_call_2f_cc,___REF_SYM(90,___S_u_23_call_2f_cc),___REF_FAL,7,0)
,___DEF_LBL_PROC(___H_u_23_call_2f_cc,1,-1)
,___DEF_LBL_RET(___H_u_23_call_2f_cc,___IFD(___RETI,2,4,0x3f0L))
,___DEF_LBL_PROC(___H_u_23_call_2f_cc,3,-1)
,___DEF_LBL_RET(___H_u_23_call_2f_cc,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_RET(___H_u_23_call_2f_cc,___IFD(___RETI,1,4,0x3f0L))
,___DEF_LBL_PROC(___H_u_23_call_2f_cc,1,2)
,___DEF_LBL_RET(___H_u_23_call_2f_cc,___IFD(___RETI,0,0,0x3fL))
___END_LBL

___BEGIN_OFD
 ___DEF_OFD(___RETI,12,2)
               ___GCMAP1(0x3f03fL)
___END_OFD

___BEGIN_MOD_PRM
___DEF_MOD_PRM(22,___G_shim_23_,1)
___DEF_MOD_PRM(3,___G_bound_3f_,9)
___DEF_MOD_PRM(107,___G_user_2d_var,11)
___DEF_MOD_PRM(24,___G_trap,17)
___DEF_MOD_PRM(108,___G_with_2d_traps,29)
___DEF_MOD_PRM(23,___G_translate,32)
___DEF_MOD_PRM(5,___G_fix_3f_,79)
___DEF_MOD_PRM(1,___G__2d__3e_fl,81)
___DEF_MOD_PRM(10,___G_num_3f_,84)
___DEF_MOD_PRM(12,___G_op_2b_,86)
___DEF_MOD_PRM(41,___G_u_23__2b_,93)
___DEF_MOD_PRM(13,___G_op_2d_,105)
___DEF_MOD_PRM(42,___G_u_23__2d_,112)
___DEF_MOD_PRM(11,___G_op_2a_,125)
___DEF_MOD_PRM(40,___G_u_23__2a_,132)
___DEF_MOD_PRM(6,___G_fxdiv,144)
___DEF_MOD_PRM(43,___G_u_23__2f_,146)
___DEF_MOD_PRM(46,___G_u_23__3d_,162)
___DEF_MOD_PRM(44,___G_u_23__3c_,173)
___DEF_MOD_PRM(47,___G_u_23__3e_,184)
___DEF_MOD_PRM(45,___G_u_23__3c__3d_,195)
___DEF_MOD_PRM(48,___G_u_23__3e__3d_,206)
___DEF_MOD_PRM(50,___G_u_23_bitwise_2d_and,217)
___DEF_MOD_PRM(51,___G_u_23_bitwise_2d_or,227)
___DEF_MOD_PRM(52,___G_u_23_bitwise_2d_xor,237)
___DEF_MOD_PRM(79,___G_u_23_quotient,247)
___DEF_MOD_PRM(81,___G_u_23_remainder,251)
___DEF_MOD_PRM(85,___G_u_23_shift_2d_left,254)
___DEF_MOD_PRM(86,___G_u_23_shift_2d_right,257)
___DEF_MOD_PRM(105,___G_u_23_wrap_2b_,260)
___DEF_MOD_PRM(106,___G_u_23_wrap_2d_,263)
___DEF_MOD_PRM(104,___G_u_23_wrap_2a_,266)
___DEF_MOD_PRM(64,___G_u_23_fixnum_3f_,269)
___DEF_MOD_PRM(69,___G_u_23_flonum_3f_,271)
___DEF_MOD_PRM(63,___G_u_23_fixnum_2d__3e_flonum,273)
___DEF_MOD_PRM(66,___G_u_23_flonum_2d__3e_fixnum,277)
___DEF_MOD_PRM(70,___G_u_23_flsqrt,280)
___DEF_MOD_PRM(65,___G_u_23_flfloor,284)
___DEF_MOD_PRM(67,___G_u_23_flonum_2d_high,288)
___DEF_MOD_PRM(68,___G_u_23_flonum_2d_low,292)
___DEF_MOD_PRM(72,___G_u_23_make_2d_flonum,296)
___DEF_MOD_PRM(7,___G_index_3f_,300)
___DEF_MOD_PRM(16,___G_range_3f_,302)
___DEF_MOD_PRM(53,___G_u_23_byte_2d_ref,304)
___DEF_MOD_PRM(54,___G_u_23_byte_2d_set_21_,307)
___DEF_MOD_PRM(73,___G_u_23_make_2d_string,310)
___DEF_MOD_PRM(88,___G_u_23_string_2d_copy_21_,315)
___DEF_MOD_PRM(91,___G_u_23_string_3d__3f_,322)
___DEF_MOD_PRM(89,___G_u_23_string_2d_hash,326)
___DEF_MOD_PRM(28,___G_u_23__25_closure_2d_parts,331)
___DEF_MOD_PRM(95,___G_u_23_symbol_2d_name,334)
___DEF_MOD_PRM(94,___G_u_23_symbol_2d_hash,338)
___DEF_MOD_PRM(93,___G_u_23_symbol_2d_bound_3f_,343)
___DEF_MOD_PRM(96,___G_u_23_symbol_2d_value,347)
___DEF_MOD_PRM(84,___G_u_23_set_2d_symbol_2d_value_21_,353)
___DEF_MOD_PRM(8,___G_make_2d_rec,357)
___DEF_MOD_PRM(17,___G_rec_2d_copy,360)
___DEF_MOD_PRM(21,___G_rec_3f_,363)
___DEF_MOD_PRM(18,___G_rec_2d_fields,365)
___DEF_MOD_PRM(20,___G_rec_2d_fields_2d_set_21_,367)
___DEF_MOD_PRM(19,___G_rec_2d_fields_2d_set,369)
___DEF_MOD_PRM(80,___G_u_23_record_3f_,372)
___DEF_MOD_PRM(33,___G_u_23__25_record,374)
___DEF_MOD_PRM(36,___G_u_23__25_record_3f_,378)
___DEF_MOD_PRM(34,___G_u_23__25_record_2d_ref,380)
___DEF_MOD_PRM(35,___G_u_23__25_record_2d_set_21_,382)
___DEF_MOD_PRM(14,___G_port,384)
___DEF_MOD_PRM(32,___G_u_23__25_read,386)
___DEF_MOD_PRM(39,___G_u_23__25_write,397)
___DEF_MOD_PRM(31,___G_u_23__25_open,409)
___DEF_MOD_PRM(27,___G_u_23__25_close,421)
___DEF_MOD_PRM(30,___G_u_23__25_exit,427)
___DEF_MOD_PRM(26,___G_u_23__25_clock,430)
___DEF_MOD_PRM(61,___G_u_23_eof_2d_object,435)
___DEF_MOD_PRM(49,___G_u_23_apply,437)
___DEF_MOD_PRM(29,___G_u_23__25_dynamic,442)
___DEF_MOD_PRM(38,___G_u_23__25_thread,444)
___DEF_MOD_PRM(37,___G_u_23__25_set_2d_dynamic_21_,446)
___DEF_MOD_PRM(55,___G_u_23_call_2f_cc,448)
___END_MOD_PRM

___BEGIN_MOD_C_INIT
___END_MOD_C_INIT

___BEGIN_MOD_GLO
___DEF_MOD_GLO(22,___G_shim_23_,1)
___DEF_MOD_GLO(3,___G_bound_3f_,9)
___DEF_MOD_GLO(107,___G_user_2d_var,11)
___DEF_MOD_GLO(24,___G_trap,17)
___DEF_MOD_GLO(108,___G_with_2d_traps,29)
___DEF_MOD_GLO(23,___G_translate,32)
___DEF_MOD_GLO(5,___G_fix_3f_,79)
___DEF_MOD_GLO(1,___G__2d__3e_fl,81)
___DEF_MOD_GLO(10,___G_num_3f_,84)
___DEF_MOD_GLO(12,___G_op_2b_,86)
___DEF_MOD_GLO(41,___G_u_23__2b_,93)
___DEF_MOD_GLO(13,___G_op_2d_,105)
___DEF_MOD_GLO(42,___G_u_23__2d_,112)
___DEF_MOD_GLO(11,___G_op_2a_,125)
___DEF_MOD_GLO(40,___G_u_23__2a_,132)
___DEF_MOD_GLO(6,___G_fxdiv,144)
___DEF_MOD_GLO(43,___G_u_23__2f_,146)
___DEF_MOD_GLO(46,___G_u_23__3d_,162)
___DEF_MOD_GLO(44,___G_u_23__3c_,173)
___DEF_MOD_GLO(47,___G_u_23__3e_,184)
___DEF_MOD_GLO(45,___G_u_23__3c__3d_,195)
___DEF_MOD_GLO(48,___G_u_23__3e__3d_,206)
___DEF_MOD_GLO(50,___G_u_23_bitwise_2d_and,217)
___DEF_MOD_GLO(51,___G_u_23_bitwise_2d_or,227)
___DEF_MOD_GLO(52,___G_u_23_bitwise_2d_xor,237)
___DEF_MOD_GLO(79,___G_u_23_quotient,247)
___DEF_MOD_GLO(81,___G_u_23_remainder,251)
___DEF_MOD_GLO(85,___G_u_23_shift_2d_left,254)
___DEF_MOD_GLO(86,___G_u_23_shift_2d_right,257)
___DEF_MOD_GLO(105,___G_u_23_wrap_2b_,260)
___DEF_MOD_GLO(106,___G_u_23_wrap_2d_,263)
___DEF_MOD_GLO(104,___G_u_23_wrap_2a_,266)
___DEF_MOD_GLO(64,___G_u_23_fixnum_3f_,269)
___DEF_MOD_GLO(69,___G_u_23_flonum_3f_,271)
___DEF_MOD_GLO(63,___G_u_23_fixnum_2d__3e_flonum,273)
___DEF_MOD_GLO(66,___G_u_23_flonum_2d__3e_fixnum,277)
___DEF_MOD_GLO(70,___G_u_23_flsqrt,280)
___DEF_MOD_GLO(65,___G_u_23_flfloor,284)
___DEF_MOD_GLO(67,___G_u_23_flonum_2d_high,288)
___DEF_MOD_GLO(68,___G_u_23_flonum_2d_low,292)
___DEF_MOD_GLO(72,___G_u_23_make_2d_flonum,296)
___DEF_MOD_GLO(7,___G_index_3f_,300)
___DEF_MOD_GLO(16,___G_range_3f_,302)
___DEF_MOD_GLO(53,___G_u_23_byte_2d_ref,304)
___DEF_MOD_GLO(54,___G_u_23_byte_2d_set_21_,307)
___DEF_MOD_GLO(73,___G_u_23_make_2d_string,310)
___DEF_MOD_GLO(88,___G_u_23_string_2d_copy_21_,315)
___DEF_MOD_GLO(91,___G_u_23_string_3d__3f_,322)
___DEF_MOD_GLO(89,___G_u_23_string_2d_hash,326)
___DEF_MOD_GLO(28,___G_u_23__25_closure_2d_parts,331)
___DEF_MOD_GLO(95,___G_u_23_symbol_2d_name,334)
___DEF_MOD_GLO(94,___G_u_23_symbol_2d_hash,338)
___DEF_MOD_GLO(93,___G_u_23_symbol_2d_bound_3f_,343)
___DEF_MOD_GLO(96,___G_u_23_symbol_2d_value,347)
___DEF_MOD_GLO(84,___G_u_23_set_2d_symbol_2d_value_21_,353)
___DEF_MOD_GLO(8,___G_make_2d_rec,357)
___DEF_MOD_GLO(17,___G_rec_2d_copy,360)
___DEF_MOD_GLO(21,___G_rec_3f_,363)
___DEF_MOD_GLO(18,___G_rec_2d_fields,365)
___DEF_MOD_GLO(20,___G_rec_2d_fields_2d_set_21_,367)
___DEF_MOD_GLO(19,___G_rec_2d_fields_2d_set,369)
___DEF_MOD_GLO(80,___G_u_23_record_3f_,372)
___DEF_MOD_GLO(33,___G_u_23__25_record,374)
___DEF_MOD_GLO(36,___G_u_23__25_record_3f_,378)
___DEF_MOD_GLO(34,___G_u_23__25_record_2d_ref,380)
___DEF_MOD_GLO(35,___G_u_23__25_record_2d_set_21_,382)
___DEF_MOD_GLO(14,___G_port,384)
___DEF_MOD_GLO(32,___G_u_23__25_read,386)
___DEF_MOD_GLO(39,___G_u_23__25_write,397)
___DEF_MOD_GLO(31,___G_u_23__25_open,409)
___DEF_MOD_GLO(27,___G_u_23__25_close,421)
___DEF_MOD_GLO(30,___G_u_23__25_exit,427)
___DEF_MOD_GLO(26,___G_u_23__25_clock,430)
___DEF_MOD_GLO(61,___G_u_23_eof_2d_object,435)
___DEF_MOD_GLO(49,___G_u_23_apply,437)
___DEF_MOD_GLO(29,___G_u_23__25_dynamic,442)
___DEF_MOD_GLO(38,___G_u_23__25_thread,444)
___DEF_MOD_GLO(37,___G_u_23__25_set_2d_dynamic_21_,446)
___DEF_MOD_GLO(55,___G_u_23_call_2f_cc,448)
___END_MOD_GLO

___BEGIN_MOD_SYM_KEY
___DEF_MOD_SYM(0,___S__25_read,"%read")
___DEF_MOD_SYM(1,___S__25_trap,"%trap")
___DEF_MOD_SYM(2,___S__25_write,"%write")
___DEF_MOD_SYM(3,___S__2a_,"*")
___DEF_MOD_SYM(4,___S__2b_,"+")
___DEF_MOD_SYM(5,___S__2d_,"-")
___DEF_MOD_SYM(6,___S__2d__3e_fl,"->fl")
___DEF_MOD_SYM(7,___S__2f_,"/")
___DEF_MOD_SYM(8,___S__3c_,"<")
___DEF_MOD_SYM(9,___S__3c__3d_,"<=")
___DEF_MOD_SYM(10,___S__3d_,"=")
___DEF_MOD_SYM(11,___S__3e_,">")
___DEF_MOD_SYM(12,___S__3e__3d_,">=")
___DEF_MOD_SYM(13,___S_absent,"absent")
___DEF_MOD_SYM(14,___S_apply,"apply")
___DEF_MOD_SYM(15,___S_arity,"arity")
___DEF_MOD_SYM(16,___S_bitwise_2d_and,"bitwise-and")
___DEF_MOD_SYM(17,___S_bitwise_2d_or,"bitwise-or")
___DEF_MOD_SYM(18,___S_bitwise_2d_xor,"bitwise-xor")
___DEF_MOD_SYM(19,___S_bound_3f_,"bound?")
___DEF_MOD_SYM(20,___S_byte_2d_ref,"byte-ref")
___DEF_MOD_SYM(21,___S_byte_2d_set_21_,"byte-set!")
___DEF_MOD_SYM(22,___S_call,"call")
___DEF_MOD_SYM(23,___S_fields,"fields")
___DEF_MOD_SYM(24,___S_fix_3f_,"fix?")
___DEF_MOD_SYM(25,___S_fixnum_2d__3e_flonum,"fixnum->flonum")
___DEF_MOD_SYM(26,___S_flfloor,"flfloor")
___DEF_MOD_SYM(27,___S_flonum_2d__3e_fixnum,"flonum->fixnum")
___DEF_MOD_SYM(28,___S_flonum_2d_high,"flonum-high")
___DEF_MOD_SYM(29,___S_flonum_2d_low,"flonum-low")
___DEF_MOD_SYM(30,___S_flsqrt,"flsqrt")
___DEF_MOD_SYM(31,___S_fxdiv,"fxdiv")
___DEF_MOD_SYM(32,___S_index_3f_,"index?")
___DEF_MOD_SYM(33,___S_make_2d_flonum,"make-flonum")
___DEF_MOD_SYM(34,___S_make_2d_rec,"make-rec")
___DEF_MOD_SYM(35,___S_make_2d_string,"make-string")
___DEF_MOD_SYM(36,___S_num_3f_,"num?")
___DEF_MOD_SYM(37,___S_op_2a_,"op*")
___DEF_MOD_SYM(38,___S_op_2b_,"op+")
___DEF_MOD_SYM(39,___S_op_2d_,"op-")
___DEF_MOD_SYM(40,___S_overflow,"overflow")
___DEF_MOD_SYM(41,___S_port,"port")
___DEF_MOD_SYM(42,___S_quotient,"quotient")
___DEF_MOD_SYM(43,___S_range_3f_,"range?")
___DEF_MOD_SYM(44,___S_rec,"rec")
___DEF_MOD_SYM(45,___S_rec_2d_copy,"rec-copy")
___DEF_MOD_SYM(46,___S_rec_2d_fields,"rec-fields")
___DEF_MOD_SYM(47,___S_rec_2d_fields_2d_set,"rec-fields-set")
___DEF_MOD_SYM(48,___S_rec_2d_fields_2d_set_21_,"rec-fields-set!")
___DEF_MOD_SYM(49,___S_rec_3f_,"rec?")
___DEF_MOD_SYM(50,___S_remainder,"remainder")
___DEF_MOD_SYM(51,___S_shift_2d_left,"shift-left")
___DEF_MOD_SYM(52,___S_shift_2d_right,"shift-right")
___DEF_MOD_SYM(53,___S_shim,"shim")
___DEF_MOD_SYM(54,___S_shim_23_,"shim#")
___DEF_MOD_SYM(55,___S_string_2d_copy_21_,"string-copy!")
___DEF_MOD_SYM(56,___S_string_2d_hash,"string-hash")
___DEF_MOD_SYM(57,___S_string_3d__3f_,"string=?")
___DEF_MOD_SYM(58,___S_symbol_2d_name,"symbol-name")
___DEF_MOD_SYM(59,___S_translate,"translate")
___DEF_MOD_SYM(60,___S_trap,"trap")
___DEF_MOD_SYM(61,___S_u_23__25_clock,"u#%clock")
___DEF_MOD_SYM(62,___S_u_23__25_close,"u#%close")
___DEF_MOD_SYM(63,___S_u_23__25_closure_2d_parts,"u#%closure-parts")
___DEF_MOD_SYM(64,___S_u_23__25_dynamic,"u#%dynamic")
___DEF_MOD_SYM(65,___S_u_23__25_exit,"u#%exit")
___DEF_MOD_SYM(66,___S_u_23__25_open,"u#%open")
___DEF_MOD_SYM(67,___S_u_23__25_read,"u#%read")
___DEF_MOD_SYM(68,___S_u_23__25_record,"u#%record")
___DEF_MOD_SYM(69,___S_u_23__25_record_2d_ref,"u#%record-ref")
___DEF_MOD_SYM(70,___S_u_23__25_record_2d_set_21_,"u#%record-set!")
___DEF_MOD_SYM(71,___S_u_23__25_record_3f_,"u#%record?")
___DEF_MOD_SYM(72,___S_u_23__25_set_2d_dynamic_21_,"u#%set-dynamic!")
___DEF_MOD_SYM(73,___S_u_23__25_thread,"u#%thread")
___DEF_MOD_SYM(74,___S_u_23__25_write,"u#%write")
___DEF_MOD_SYM(75,___S_u_23__2a_,"u#*")
___DEF_MOD_SYM(76,___S_u_23__2b_,"u#+")
___DEF_MOD_SYM(77,___S_u_23__2d_,"u#-")
___DEF_MOD_SYM(78,___S_u_23__2f_,"u#/")
___DEF_MOD_SYM(79,___S_u_23__3c_,"u#<")
___DEF_MOD_SYM(80,___S_u_23__3c__3d_,"u#<=")
___DEF_MOD_SYM(81,___S_u_23__3d_,"u#=")
___DEF_MOD_SYM(82,___S_u_23__3e_,"u#>")
___DEF_MOD_SYM(83,___S_u_23__3e__3d_,"u#>=")
___DEF_MOD_SYM(84,___S_u_23_apply,"u#apply")
___DEF_MOD_SYM(85,___S_u_23_bitwise_2d_and,"u#bitwise-and")
___DEF_MOD_SYM(86,___S_u_23_bitwise_2d_or,"u#bitwise-or")
___DEF_MOD_SYM(87,___S_u_23_bitwise_2d_xor,"u#bitwise-xor")
___DEF_MOD_SYM(88,___S_u_23_byte_2d_ref,"u#byte-ref")
___DEF_MOD_SYM(89,___S_u_23_byte_2d_set_21_,"u#byte-set!")
___DEF_MOD_SYM(90,___S_u_23_call_2f_cc,"u#call/cc")
___DEF_MOD_SYM(91,___S_u_23_eof_2d_object,"u#eof-object")
___DEF_MOD_SYM(92,___S_u_23_fixnum_2d__3e_flonum,"u#fixnum->flonum")
___DEF_MOD_SYM(93,___S_u_23_fixnum_3f_,"u#fixnum?")
___DEF_MOD_SYM(94,___S_u_23_flfloor,"u#flfloor")
___DEF_MOD_SYM(95,___S_u_23_flonum_2d__3e_fixnum,"u#flonum->fixnum")
___DEF_MOD_SYM(96,___S_u_23_flonum_2d_high,"u#flonum-high")
___DEF_MOD_SYM(97,___S_u_23_flonum_2d_low,"u#flonum-low")
___DEF_MOD_SYM(98,___S_u_23_flonum_3f_,"u#flonum?")
___DEF_MOD_SYM(99,___S_u_23_flsqrt,"u#flsqrt")
___DEF_MOD_SYM(100,___S_u_23_make_2d_flonum,"u#make-flonum")
___DEF_MOD_SYM(101,___S_u_23_make_2d_string,"u#make-string")
___DEF_MOD_SYM(102,___S_u_23_quotient,"u#quotient")
___DEF_MOD_SYM(103,___S_u_23_record_3f_,"u#record?")
___DEF_MOD_SYM(104,___S_u_23_remainder,"u#remainder")
___DEF_MOD_SYM(105,___S_u_23_set_2d_symbol_2d_value_21_,"u#set-symbol-value!")
___DEF_MOD_SYM(106,___S_u_23_shift_2d_left,"u#shift-left")
___DEF_MOD_SYM(107,___S_u_23_shift_2d_right,"u#shift-right")
___DEF_MOD_SYM(108,___S_u_23_string_2d_copy_21_,"u#string-copy!")
___DEF_MOD_SYM(109,___S_u_23_string_2d_hash,"u#string-hash")
___DEF_MOD_SYM(110,___S_u_23_string_3d__3f_,"u#string=?")
___DEF_MOD_SYM(111,___S_u_23_symbol_2d_bound_3f_,"u#symbol-bound?")
___DEF_MOD_SYM(112,___S_u_23_symbol_2d_hash,"u#symbol-hash")
___DEF_MOD_SYM(113,___S_u_23_symbol_2d_name,"u#symbol-name")
___DEF_MOD_SYM(114,___S_u_23_symbol_2d_value,"u#symbol-value")
___DEF_MOD_SYM(115,___S_u_23_wrap_2a_,"u#wrap*")
___DEF_MOD_SYM(116,___S_u_23_wrap_2b_,"u#wrap+")
___DEF_MOD_SYM(117,___S_u_23_wrap_2d_,"u#wrap-")
___DEF_MOD_SYM(118,___S_unbound,"unbound")
___DEF_MOD_SYM(119,___S_unknown,"unknown")
___DEF_MOD_SYM(120,___S_user_2d_var,"user-var")
___DEF_MOD_SYM(121,___S_with_2d_traps,"with-traps")
___DEF_MOD_SYM(122,___S_wrap_2a_,"wrap*")
___DEF_MOD_SYM(123,___S_wrap_2b_,"wrap+")
___DEF_MOD_SYM(124,___S_wrap_2d_,"wrap-")
___DEF_MOD_KEY(0,___K_path,"path")
___DEF_MOD_KEY(1,___K_permissions,"permissions")
___END_MOD_SYM_KEY

#endif
