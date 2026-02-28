.section ".word"
   /* Game state memory locations */
  .equ CURR_STATE, 0x90001000       /* Current state of the game */
  .equ GSA_ID, 0x90001004           /* ID of the GSA holding the current state */
  .equ PAUSE, 0x90001008            /* Is the game paused or running */
  .equ SPEED, 0x9000100C            /* Current speed of the game */
  .equ CURR_STEP,  0x90001010       /* Current step of the game */
  .equ SEED, 0x90001014             /* Which seed was used to start the game */
  .equ GSA0, 0x90001018             /* Game State Array 0 starting address */
  .equ GSA1, 0x90001058             /* Game State Array 1 starting address */
  .equ CUSTOM_VAR_START, 0x90001200 /* Start of free range of addresses for custom vars */
  .equ CUSTOM_VAR_END, 0x90001300   /* End of free range of addresses for custom vars */
  .equ RANDOM, 0x40000000           /* Random number generator address */
  .equ LEDS, 0x50000000             /* LEDs address */
  .equ SEVEN_SEGS, 0x60000000       /* 7-segment display addresses */
  .equ BUTTONS, 0x70000004          /* Buttons address */

  /* States */
  .equ INIT, 0
  .equ RAND, 1
  .equ RUN, 2

  /* Colors (0bBGR) */
  .equ RED, 0x100
  .equ BLUE, 0x400

  /* Buttons */
  .equ JT, 0x10
  .equ JB, 0x8
  .equ JL, 0x4
  .equ JR, 0x2
  .equ JC, 0x1
  .equ BUTTON_2, 0x80
  .equ BUTTON_1, 0x20
  .equ BUTTON_0, 0x40

  /* LED selection */
  .equ ALL, 0xF

  /* Constants */
  .equ N_SEEDS, 4           /* Number of available seeds */
  .equ N_GSA_LINES, 10       /* Number of GSA lines */
  .equ N_GSA_COLUMNS, 12    /* Number of GSA columns */
  .equ MAX_SPEED, 10        /* Maximum speed */
  .equ MIN_SPEED, 1         /* Minimum speed */
  .equ PAUSED, 0x00         /* Game paused value */
  .equ RUNNING, 0x01        /* Game running value */

.section ".text.init"
  .globl main

main:
  li sp, CUSTOM_VAR_END /* Set stack pointer, grows downwards */

  while_True:
    call reset_game
    call get_input
    li a0, 0 #done <-- false
    while_not_done:
      call select_action
      call update_state
      call update_gsa
      call clear_leds
      call mask
      call draw_gsa
      call wait
      call decrement_step
      bne a0, x0, end_while_not_done
      call get_input
      j while_not_done
    end_while_not_done:
    j while_True
  end_while_True:

  # call reset_game

/* BEGIN:clear_leds */
clear_leds:
  li t1, 0x7FF
  li t2, LEDS
  sw t1, 0(t2)
  ret
/* END:clear_leds */

/* BEGIN:set_pixel */
set_pixel:
  li t1, 0x1010
  or t1, t1, a1
  slli t1, t1, 4
  or t1, t1, a0
  li t2, LEDS
  sw t1, 0(t2)
  ret
  
/* END:set_pixel */

/* BEGIN:wait */
wait:    
  li t1, 1
  slli t1, t1, 10
  li t3, SPEED
  lw t2, 0(t3) /* game speed from memory */         /* A TESTER, lb or lw? */
  countdown:
    sub t1, t1, t2
    bge t1, x0, countdown
  ret
/* END:wait */

/* BEGIN:set_gsa */
set_gsa:
  li t1, GSA_ID
  lb t1, 0(t1)
  add t3, a1, x0
  slli t3, t3, 2

  bne x0, t1, else_GSA1_
  li t4, GSA0
  j finish_
  else_GSA1_:
    li t4, GSA1

  finish_:
  add t3, t3, t4
  sw a0, 0(t3)
  ret
/* END:set_gsa */

/* BEGIN:get_gsa */
get_gsa:
  li t1, GSA_ID
  lb t1, 0(t1)
  mv t3, a0
  slli t3, t3, 2

  bne x0, t1, else_GSA1
  li t4, GSA0
  j finish
  else_GSA1:
  li t4, GSA1

  finish:
  add t3, t3, t4
  lw a0, 0(t3)
  ret
/* END:get_gsa */

/* BEGIN:draw_gsa */            
draw_gsa:
  addi sp, sp, -20 #allocating space on the stac
  sw ra, 16(sp)
  sw s3, 12(sp)
  sw s2, 8(sp) #pushing saves register on the stack
  sw s1, 4(sp)
  sw s0, 0(sp)

  li s0, 0
  for_y:
    li s3, N_GSA_LINES
    beq s0, s3, end_y
    mv a0, s0 #parameter of get_gsa
    call get_gsa
    mv s2, a0 #returned line of get_gsa

    li s1, 0
    for_x:
      li s3, N_GSA_COLUMNS
      beq s1, s3, end_x
      and t5, s2, 1
      li s3, 1
      beq t5, s3, turn_on
      j end_turn_on

      turn_on:
        mv a0, s1 #x-coordinate parameter
        mv a1, s0 #y-coordinate parameter
        call set_pixel
      end_turn_on:

      srli s2, s2, 1
      addi s1, s1, 1
      j for_x
    end_x:

    addi s0, s0, 1
    j for_y
  end_y:

  lw ra, 16(sp) 
  lw s3, 12(sp)
  lw s2, 8(sp)
  lw s1, 4(sp)
  lw s0, 0(sp) #popping saves register off the stack
  addi sp, sp, 20 #de-allocating space off the stack
  
  ret

/* END:draw_gsa */

/* BEGIN:random_gsa */
random_gsa:
  addi sp, sp, -24 #allocating space on the stack
  sw ra, 20(sp)
  sw s0, 16(sp) #pushing saves register on the stack
  sw s1, 12(sp)
  sw s2, 8(sp)
  sw s3, 4(sp)
  sw s4, 0(sp)

  li s0, RANDOM
  li a0, 0 #the GSA line
  li a1, 0 #the y-coordinate
  li s1, 9 #end condition
  li s3, 0 #x-coordinate counter
  li s4, 11 #new line condition

  for_random:
    lw t1, 0(s0)
    and t1, t1, 1
    add a0, a0, t1
    beq s3, s4, call_set #x == 11 ?
    addi s3, s3, 1
    slli a0, a0, 1
    j for_random

    call_set:
      call set_gsa
      beq a1, s1, for_random_end #y == 9 ?
      addi a1, a1, 1
      li a0, 0
      li s3, 0
      j for_random

  for_random_end:

  lw ra, 20(sp)
  lw s0, 16(sp) #pushing saves register on the stack
  lw s1, 12(sp)
  lw s2, 8(sp)
  lw s3, 4(sp)
  lw s4, 0(sp)
  addi sp, sp, 24

  ret

/* END:random_gsa */

/* BEGIN:change_speed */
change_speed:
  la t2, SPEED
  lb t0, 0(t2)
  beq a0, x0, increment_speed
  decrement_speed:
    li t1, MIN_SPEED
    beq t0, t1, finish_change_speed
    addi t0, t0, -1
    j finish_change_speed

  increment_speed:
    li t1, MAX_SPEED
    beq t0, t1, finish_change_speed
    addi t0, t0, 1

  finish_change_speed:
    sb t0, 0(t2)
  ret
/* END:change_speed */

/* BEGIN:pause_game */
pause_game:
  la t0, PAUSE
  lb t1, 0(t0)
  beq t1, x0, resume

  continue:
    li t1, PAUSED
    sb t1, 0(t0)
    j finish_pause_game

  resume:
    li t1, RUNNING
    sb t1, 0(t0)

  finish_pause_game:
  ret

/* END:pause_game */

/* BEGIN:change_steps */
change_steps:
  la t0, CURR_STEP
  lw t1, 0(t0)
  li t2, 1 #the increment element

  change_steps_button0:
  beq a0, x0, change_steps_button1
  add t1, t1, t2

  change_steps_button1:
  slli t2, t2, 4
  beq a1, x0, change_steps_button2
  add t1, t1, t2

  change_steps_button2:
  slli t2, t2, 4
  beq a2, x0, finish_change_steps
  add t1, t1, t2

  finish_change_steps:
    sw t1, 0(t0)
  ret
/* END:change_steps */

/* BEGIN:set_seed */
set_seed:
  addi sp, sp, -12 #allocating space on the stack
  sw ra, 8(sp)
  sw s1, 4(sp)
  sw s0, 0(sp)

  li t0, SEED
  lw a0, 0(t0)

  la s0, SEEDS
  slli s1, a0, 2 #seedID*4 to get address of seedID
  add s1, s1, s0
  lw s1, 0(s1) #seed
  lw a0, 0(s1)
  li a1, 0
  li s0, N_GSA_LINES

  for_set_seed:
    call set_gsa
    addi a1, a1, 1
    beq a1, s0, end_for_set_seed
    addi s1, s1, 4 #pc <- pc + 4
    lw a0, 0(s1)
    j for_set_seed

  end_for_set_seed:
  lw ra, 8(sp) #dealocating space ôn the stack
  lw s1, 4(sp)
  lw s0, 0(sp)
  addi sp, sp, 12
  ret
/* END:set_seed */

/* BEGIN:increment_seed */
increment_seed:
  addi sp, sp, -4 #alocating space for return address
  sw ra, 0(sp)

  li t2, SEED
  lw t1, 0(t2)
  addi t1, t1, 1
  li t3, N_SEEDS
  blt t1, t3, init_increment_seed #equivalent to CURR_STATE == INIT ? (seedID < N_SEEDS)
  bge t1, t3, rand_increment_seed #euivalent to CURR:STATE == RAND ? (seedID >= N_SEEDS)
  j finish_increment_seed

  init_increment_seed:
    sw t1, 0(t2)
    mv a0, t1
    call set_seed
    j finish_increment_seed
  
  rand_increment_seed:
    call random_gsa

  finish_increment_seed:
    lw ra, 0(sp) #dealocating space for return address
    addi sp, sp, 4
  ret
/* END:increment_seed */

/* BEGIN:update_state */
update_state:
  addi sp, sp, -4
  sw ra, 0(sp)

  li t1, CURR_STATE
  lw t2, 0(t1)
  li t3, INIT
  beq t2, t3, INIT_update_state
  li t3, RAND
  beq t2, t3, RAND_update_state
  j RUN_update_state

    to_rand:
      li t3, RAND
      sb t3, 0(t1)
      j finish_update_state
    to_run:
      li t3, RUN
      sb t3, 0(t1)
      # call pause_game
      li t0, PAUSE
      li t1, 1
      sb t1, 0(t0)
      j finish_update_state
    to_init:
      li t3, INIT
      sb t3, 0(t1)
      call reset_game
      j finish_update_state


  INIT_update_state:
    li t3, JR
    and t4, a0, t3
    beq t4, t3, to_run
    li t3, JC
    and t4, a0, t3
    beq t4, t3, init_jc_check2
    j finish_update_state
    init_jc_check2:
      li t3, N_SEEDS
      li t2, SEED
      lw t2, 0(t2)
      beq t2, t3, to_rand
    j finish_update_state

  RAND_update_state:
    li t3, JR
    and t4, a0, t3
    beq t4, t3, to_run
    j finish_update_state

  RUN_update_state:
    li t3, JB
    and t4, a0, t3
    beq t4, t3, to_init
    li t0, CURR_STEP
    lw t0, 0(t0)
    beqz t0, to_init


  finish_update_state:
    lw ra, 0(sp)
    addi sp, sp, 4
  ret

/* END:update_state */

/* BEGIN:select_action */
select_action:
  addi sp, sp, -8
  sw ra, 4(sp)
  sw s0, 0(sp)

  mv s0, a0
  la t1, CURR_STATE
  lb t1, 0(t1)
  li t2, INIT
  beq t1, t2, INIT_select_action
  li t2, RAND
  beq t1, t2, RAND_select_action
  j RUN_select_action

  INIT_select_action:
    li t2, JC
    and t4, s0, t2
    beq t4, t2, go_through_seeds
    j change_steps_check
    go_through_seeds:
      call increment_seed
    change_steps_check:
      li t2, BUTTON_0
      and t3, s0, t2
      beq t3, x0, b0_0
      j b0_1
      b0_0:
        li a0, 0
        j end_b0
      b0_1:
        li a0, 1
      end_b0:
      
      li t2, BUTTON_1
      and t3, s0, t2
      beq t3, x0, b1_0
      j b1_1
      b1_0:
        li a1, 0
        j end_b1
      b1_1:
        li a1, 1
      end_b1:

      li t2, BUTTON_2
      and t3, s0, t2
      beq t3, x0, b2_0
      j b2_1
      b2_0:
        li a2, 0
        j end_b2
      b2_1:
        li a2, 1
      end_b2:
      or t3, a0, a1
      or t3, t3, a2
      beq t3, x0, finish_select_action
      call change_steps
      j finish_select_action


  RAND_select_action:
    li t1, JC
    and t4, s0, t1
    beq t4, t1, RAND_new_random_gsa
    j change_steps_check
    RAND_new_random_gsa:
      call random_gsa
    j change_steps_check
    

  RUN_select_action:
    li t1, JC
    and t4, s0, t1
    beq t4, t1, pause_unpause
    j end_pause_unpause
    pause_unpause:
      call pause_game
    end_pause_unpause:

    li t1, JR
    and t4, s0, t1
    beq t4, t1, speed_plus
    li t1, JL
    and t4, s0, t1
    beq t4, t1, speed_minus
    j end_speed_change_checks
    speed_plus:
      li a0, 0
      j speed_change_call
    speed_minus:
      li a0, 1
    speed_change_call:
      call change_speed
    end_speed_change_checks:

    li t1, JT
    and t4, s0, t1
    beq t4, t1, RUN_new_random_gsa
    j finish_select_action
    RUN_new_random_gsa:
      call random_gsa
    j finish_select_action

  finish_select_action:
    mv a0, s0
    lw ra, 4(sp)
    lw s0, 0(sp)
    addi sp, sp, 8
  ret

/* END:select_action */

/* BEGIN:cell_fate */
cell_fate:
  li t0, 2
  blt a0, t0, cell_dies # x < 2
  beq a0, t0, cell_remains  # x == 2
  li t0, 3
  beq a0, t0, cell_lives # x == 3
  li t0, 4
  bge a0, t0, cell_dies # 3 < x

  cell_lives:
    li a0, 1
    j finish_cell_fate
  cell_dies:
    li a0, 0
    j finish_cell_fate
  cell_remains:
    mv a0, a1
  finish_cell_fate:
  ret
/* END:cell_fate */

/* BEGIN:find_neighbours */
find_neighbours:
  addi sp, sp, -16
  sw ra, 12(sp)
  sw s2, 8(sp)
  sw s1, 4(sp)
  sw s0, 0(sp)

  mv s1, a0 #x-coordinate
  mv s2, a1 #y-coordinate
  addi s1, s1, -1
  call check_s1_mod12
  j end_check_s1_mod12
  check_s1_mod12: #inner function
    li t0, N_GSA_COLUMNS
    bge s1, t0, mod12_minus
    blt s1, x0, mod12_plus
    j end_mod12
    mod12_minus:
      addi s1, s1, -12
      j end_mod12
    mod12_plus:
      addi s1, s1, 12
    end_mod12:
    ret
  end_check_s1_mod12:

  addi s2, s2, -1
  call check_s2_mod10
  j end_check_s2_mod10
  check_s2_mod10: #inner function
    li t0, N_GSA_LINES
    bge s2, t0, mod10_minus
    blt s2, x0, mod10_plus
    j end_mod10
    mod10_minus:
      addi s2, s2, -10
      j end_mod10
    mod10_plus:
      addi s2, s2, 10
    end_mod10:
    ret
  end_check_s2_mod10:

  li s0, 0 # neighbour counter

  j line_y_minus_1
  count_all3_neighbours: #inner function: parameters: s1 = x-1, s2 = desired y
    addi sp, sp, -12
    sw ra, 8(sp)
    sw s5, 4(sp)
    sw s4, 0(sp)

    mv t2, s1 #store s1 value
    li s4, 0 #loop-counter
    li s5, 3 #break condition
    mv a0, s2
    call get_gsa
    loop_x_neighbours:
      srl t1, a0, s1
      andi t1, t1, 1
      add s0, s0, t1

      addi s4, s4, 1
      beq s4, s5, end_loop_x_neighbours
      addi s1, s1, 1
      call check_s1_mod12
      j loop_x_neighbours
    end_loop_x_neighbours:
      mv s1, t2 #move back s1 original value
      call check_s1_mod12

      lw ra, 8(sp)
      lw s5, 4(sp)
      lw s4, 0(sp)
      addi sp, sp, 12
    ret


  line_y_minus_1:
    call count_all3_neighbours
 
  line_y_0:
    addi s2, s2, 1
    call check_s2_mod10
    mv a0, s2
    call get_gsa
    srl t1, a0, s1
    andi t1, t1, 1
    add s0, s0, t1

    addi s1, s1, 1
    call check_s1_mod12
    srl t1, a0, s1
    andi t1, t1, 1
    mv a1, t1 # this cell state

    addi s1, s1, 1
    call check_s1_mod12
    srl t1, a0, s1
    andi t1, t1, 1
    add s0, s0, t1
    addi s1, s1, -2
    call check_s1_mod12

  line_y_plus_1:
    addi s2, s2, 1
    call check_s2_mod10
    call count_all3_neighbours

  finish_find_neighbours:
    mv a0, s0 # total living neighbours
    lw ra, 12(sp)
    lw s2, 8(sp)
    lw s1, 4(sp)
    lw s0, 0(sp)
    addi sp, sp, 16
  ret

/* END:find_neighbours */

/* BEGIN:update_gsa */
update_gsa:
  addi sp, sp, -28
  sw ra, 24(sp)
  sw s5, 20(sp)
  sw s4, 16(sp) 
  sw s3, 12(sp) 
  sw s2, 8(sp) 
  sw s1, 4(sp)  
  sw s0, 0(sp) 

  li s0, PAUSE
  lb s0, 0(s0)
  li s1, PAUSED
  beq s0, s1, finish_update_gsa

  li s1, 0 #y-coordinate
  li s3, N_GSA_LINES
  li s2, N_GSA_COLUMNS
  li s5, GSA_ID
  lb s5, 0(s5)
  beq s5, x0, CURR_is_GSA0
  j CURR_is_GSA1
  CURR_is_GSA0:
    li s5, GSA1
    j end_identification
  CURR_is_GSA1:
    li s5, GSA0
  end_identification:

  y_loop_update_gsa:
    li s4, 0 # the new GSA element
    li s0, 0 #x-coordinate
    # mv a1, s1
    x_loop_update_gsa:
      mv a1, s1
      mv a0, s0
      call find_neighbours
      call cell_fate
      sll a0, a0, s0
      or s4, s4, a0

      addi s0, s0, 1
      bne s0, s2, x_loop_update_gsa
    end_x_loop_update_gsa:
      sw s4, 0(s5)
      addi s5, s5, 4
      addi s1, s1, 1
      bne s1, s3, y_loop_update_gsa
  end_y_loop_update_gsa:

  invert_GSA:
    li t0, GSA_ID
    lb t1, 0(t0)
    beq t1, x0, invert_ID_to_1
    j invert_ID_to_0
    invert_ID_to_1:
      li t1, 1
      j end_invert_ID
    invert_ID_to_0:
      li t1, 0
    end_invert_ID:
      sw t1, 0(t0)

  finish_update_gsa:
    lw ra, 24(sp)
    lw s5, 20(sp)
    lw s4, 16(sp) 
    lw s3, 12(sp) 
    lw s2, 8(sp) 
    lw s1, 4(sp)  
    lw s0, 0(sp) 
    addi sp, sp, 28
  ret
/* END:update_gsa */

/* BEGIN:get_input */
get_input:
  li t0, BUTTONS
  lw a0, 0(t0)
  sw x0, 0(t0)
  ret
/* END:get_input */

/* BEGIN:decrement_step */
decrement_step:
  li t0, CURR_STATE
  lb t0, 0(t0)
  li t1, RUN
  bne t0, t1, return0_and_display
  li t0, PAUSE
  lb t0, 0(t0)
  li t1, RUNNING
  bne t0, t1, return0_and_display #optimizing case run and paused
  li t0, CURR_STEP
  lw t1, 0(t0)
  bne t1, x0, decrementing
  li a0, 1
  j end_decrement_step

  decrementing:
    addi t1, t1, -1
    sw t1, 0(t0)
  return0_and_display:
    li a0, 0
    li t0, CURR_STEP
    lw t0, 0(t0)
    li t1, 0xF #mask
    la t2, font_data
    li t3, 0 #the final display
    li t6, 0 #the counter

    diplay_loop:
      and t4, t0, t1
      sll t6, t6, 2
      srl t4, t4, t6
      srl t6, t6, 2
      sll t4, t4, 2

      add t5, t2, t4
      lw t5, 0(t5)
      sll t4, t6, 3
      sll t5, t5, t4
      or t3, t3, t5

      addi t6, t6, 1
      li t4, 4
      beq t6, t4, end_display_loop
      slli t1, t1, 4
      j diplay_loop
    end_display_loop:
    li t0, SEVEN_SEGS
    sw t3, 0(t0)

  end_decrement_step:
  ret
/* END:decrement_step */

/* BEGIN:reset_game */
reset_game:
  addi sp, sp, -4
  sw ra, 0(sp)

  li t0, GSA_ID
  sw x0, 0(t0)

  li t0, PAUSE
  li t1, PAUSED
  sb t1, 0(t0)

  li t0, SPEED
  li t1, MIN_SPEED
  sb t1, 0(t0)

  li t0, CURR_STATE
  li t1, INIT
  sb t1, 0(t0)

  li t0, SEED
  sb x0, 0(t0)
  mv a0, x0
  call set_seed
  call clear_leds
  call draw_gsa

  li t0, CURR_STEP
  li t1, 1
  sw t1, 0(t0)
  call decrement_step

  lw ra, 0(sp)
  addi sp, sp, 4

  ret

/* END:reset_game */

/* BEGIN:mask */
mask:
  addi sp, sp, -24
  sw ra, 20(sp)
  sw s4, 16(sp)
  sw s3, 12(sp)
  sw s2, 8(sp)
  sw s1, 4(sp)
  sw s0, 0(sp)

  li s0, SEED
  lw s0, 0(s0)
  slli s0, s0, 2
  la s1, MASKS
  add s1, s1, s0
  lw s1, 0(s1) #the corresponding mask adress

  li s2, 0 #y-coordinate counter
  li s3, N_GSA_LINES
  li s4, LEDS

  mask_loop:
    lw s0, 0(s1) #mask-N, word-0  10010
    drawing_walls:
      mv t0, s2
      slli t0, t0, 4
      ori t0, t0, ALL
      or t1, t0, BLUE
      mv t0, s0
      xori t0, t0, -1
      slli t0, t0, 16
      or t1, t1, t0
      sw t1, 0(s4)
    mv a0, s2
    call get_gsa
    and a0, a0, s0
    mv a1, s2
    call set_gsa

    addi s2, s2, 1
    beq s2, s3, end_mask_loop
    addi s1, s1, 4
    j mask_loop
  end_mask_loop:

  lw ra, 20(sp)
  lw s4, 16(sp)
  lw s3, 12(sp)
  lw s2, 8(sp)
  lw s1, 4(sp)
  lw s0, 0(sp)
  addi sp, sp, 24
  ret

/* END:mask */

/* 7-segment display */
font_data:
  .word 0x3F
  .word 0x06
  .word 0x5B
  .word 0x4F
  .word 0x66
  .word 0x6D
  .word 0x7D
  .word 0x07
  .word 0x7F
  .word 0x6F
  .word 0x77
  .word 0x7C
  .word 0x39
  .word 0x5E
  .word 0x79
  .word 0x71

  seed0:
	.word 0xC00
	.word 0xC00
	.word 0x000
	.word 0x060
	.word 0x0A0
	.word 0x0C6
	.word 0x006
	.word 0x000
  .word 0x000
  .word 0x000

seed1:
	.word 0x000
	.word 0x000
	.word 0x05C
	.word 0x040
	.word 0x240
	.word 0x200
	.word 0x20E
	.word 0x000
  .word 0x000
  .word 0x000

seed2:
	.word 0x000
	.word 0x010
	.word 0x020
	.word 0x038
	.word 0x000
	.word 0x000
	.word 0x000
	.word 0x000
  .word 0x000
  .word 0x000

seed3:
	.word 0x000
	.word 0x000
	.word 0x090
	.word 0x008
	.word 0x088
	.word 0x078
	.word 0x000
	.word 0x000
  .word 0x000
  .word 0x000


# Predefined seeds
SEEDS:
  .word seed0
  .word seed1
  .word seed2
  .word seed3

mask0:
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
  .word 0xFFF
  .word 0xFFF

mask1:
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0x1FF
	.word 0x1FF
	.word 0x1FF
  .word 0x1FF
  .word 0x1FF

mask2:
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
	.word 0x7FF
  .word 0x7FF
  .word 0x7FF

mask3:
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0x000
  .word 0x000
  .word 0x000

mask4:
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0xFFF
	.word 0x000
  .word 0x000
  .word 0x000

MASKS:
  .word mask0
  .word mask1
  .word mask2
  .word mask3
  .word mask4
