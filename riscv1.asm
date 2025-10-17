# - Prompts user for N (1..10), reads array A of N integers,
# - Transforms A -> B:
#     k = (N+1)/2 (ceil(N/2))
#     Copy A[0..k-1] to B at even positions (0,2,4,...)
#     Copy A[k..N-1] to B at odd positions (1,3,5,...)
# - Prints A and B

    .data
msg_enter_N:
    .asciz "Enter N (1..10): "
msg_err_N_range:
    .asciz "Error: N must be in range 1..10. Exiting.\n"
msg_enter_elem:
    .asciz "Enter element "
msg_array_A:
    .asciz "Original array A:\n"
msg_array_B:
    .asciz "Resulting array B:\n"
msg_len_eq:
    .asciz " N = "
colon_space:
    .asciz ": "

    .align 2

A_space:
    .space 40
B_space:
    .space 40

    .text
    .globl main

# -----------------------------------------------------------------------------
# Macros
# -----------------------------------------------------------------------------

# push: save register on stack
.macro push(%x)
	addi sp sp -4
	sw %x (sp)
.end_macro

# pop: restore register from stack
.macro pop(%x)
	lw %x (sp)
	addi sp sp 4
.end_macro


# print integer (decimal) from a register
.macro print_int_dec (%x)
	push (a0)
	push (a7)
	mv a0 %x
	li a7 1
	ecall
	pop (a7)
	pop (a0)
.end_macro

# print immediate integer
.macro print_imm_int (%x)
	li a0 %x
	li a7 1
	ecall
.end_macro


# print string label: expects a label name as macro argument
.macro print_str (%label)
	la a0 %label
	li a7 4
	ecall
.end_macro

# print a single character immediate
.macro print_char_imm (%c)
	li a0 %c
	li a7 11
	ecall
.end_macro


# Print newline character. Uses print_char_imm internally.
.macro newline
	print_char_imm '\n'
.end_macro

# Read integer from console into a0
.macro read_int_a0
	li a7 5
	ecall
.end_macro

# do_exit
.macro do_exit
	li a7 10
	ecall
.end_macro

# -----------------------------------------------------------------------------
# main
# -----------------------------------------------------------------------------
main:
	# call read_N -> a0
	jal read_N
	mv s2 a0			# s2 := N

	# read_array(ptr = &A_space, N = s2)
	la a0 A_space
	mv a1 s2
	jal read_array

	# print A: a0 = &A_space, a1 = s2, a2 = &msg_array_A
	la a0 A_space
	mv a1 s2
	la a2 msg_array_A
	jal print_array

	# reorder A -> B:
	# a0 = &A_space (src), a1 = s2 (N), a2 = &B_space (dst)
	la a0 A_space
	mv a1 s2
	la a2 B_space
	jal reorder_A_to_B_even_odd
	mv s3 a0			# s3 := lenB

	# print B
	la a0 B_space
	mv a1 s3
	la a2 msg_array_B
	jal print_array

	do_exit

# -----------------------------------------------------------------------------
# read_N
# -----------------------------------------------------------------------------
read_N:
	push (ra)

	la a0 msg_enter_N
	li a7 4
	ecall

	read_int_a0			# a0 := user input

	li t0 1
	blt a0 t0 invalid_N
	li t0 10
	bgt a0 t0 invalid_N

	pop (ra)
	ret

invalid_N:
	la a0 msg_err_N_range
	li a7 4
	ecall
	newline
	do_exit

# -----------------------------------------------------------------------------
# read_array(ptr in a0, N in a1)
# -----------------------------------------------------------------------------
read_array:
	push (ra)

	mv t2 a0			# t2 := dest ptr
	mv t1 a1			# t1 := N
	li t0 0				# t0 := i

read_array_loop:
	bge t0 t1 read_array_done

	la a0 msg_enter_elem
	li a7 4
	ecall

	addi t3 t0 1
	print_int_dec t3
	print_char_imm ' '

	read_int_a0
	sw a0 0(t2)
	addi t2 t2 4

	addi t0 t0 1
	j read_array_loop

read_array_done:
	pop (ra)
	ret

# -----------------------------------------------------------------------------
# print_array(ptr in a0, N in a1, label_ptr in a2)
# -----------------------------------------------------------------------------
print_array:
	push (ra)

	mv t2 a0			# t2 := ptr
	mv t1 a1			# t1 := N
	mv t0 a2			# t0 := label_ptr

	mv a0 t0
	li a7 4
	ecall

	la a0 msg_len_eq
	li a7 4
	ecall

	print_int_dec t1
	newline
	
	li t3 0			# t3 := i
	
print_array_loop:
	bge t3 t1 print_array_done

	lw t4 0(t2)
	addi t5 t3 1
	print_int_dec t5
	la a0 colon_space
	li a7 4
	ecall
	print_int_dec t4
	newline

	addi t2 t2 4
	addi t3 t3 1
	j print_array_loop

print_array_done:
	pop (ra)
	ret

# -----------------------------------------------------------------------------
# reorder_A_to_B_even_odd(src_ptr in a0, src_len in a1, dst_ptr in a2)
#  k = (N+1)/2
#  copy A[0..k-1] to B at even positions (0,2,4...)
#  copy A[k..N-1] to B at odd positions (1,3,5...)
# -----------------------------------------------------------------------------
reorder_A_to_B_even_odd:
	push (ra)
	push (s0)

	mv t0 a0			# t0 := src_base
	mv t1 a1			# t1 := N
	mv t2 a2			# t2 := dst_base

	addi t3 t1 1
	srli t3 t3 1		# t3 := k = (N+1)/2

	mv t4 t2			# t4 := even_dest (starts at dst_base)
	addi t5 t2 4		# t5 := odd_dest (starts at dst_base + 4)

	slli t6 t3 2		# t6 := k * 4 (bytes)
	add t6 t0 t6		# t6 := src_base + k*4
	mv s0 t6			# s0 := src_odd_ptr (A[k])

pass_even:
	beqz t3 pass_even_done
	lw t6 0(t0)
	sw t6 0(t4)
	addi t0 t0 4
	addi t4 t4 8
	addi t3 t3 -1
	j pass_even
	
pass_even_done:
	# remaining = N - k
	mv t3 a1
	addi t6 a1 1
	srli t6 t6 1		# t6 := k
	sub t3 t3 t6		# t3 := remaining

pass_odd:
	beqz t3 pass_odd_done
	lw t6 0(s0)
	sw t6 0(t5)
	addi s0 s0 4
	addi t5 t5 8
	addi t3 t3 -1
	j pass_odd
	
pass_odd_done:
	mv a0 a1			# return N

	pop (s0)
	pop (ra)
	ret
