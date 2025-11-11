Per executar projecte:
    Ctrl + Shift + B --> JSON - Run task: compilar → simular → obrir GTKWave

TIPUS INSTRUCCIONS:
- LOAD: LW x1 3(x2) - guardem a x1 el que hi hagi a l'adressa x2 + 3 (rs1 + imm de dmem, on input direcció, output valor)

LLISTAT MUXUS (implementats) A CPU.SV:
- MUX_Ra: opcode == BRANCH
- MUX_Rb: opcode == LOAD || opcode == STORE 
- MUX_Mem: opcode == LOAD
- MUX_PC: opcode == BRANCH && (branch_taken)

TODO:
Mirar el offset de la cpu que no se usa

8. Store→Load misma dirección (según tu DMEM)
Si tu memoria es síncrona típica, 
quizá necesites 1 stall o memory-forwarding. 
Opcional si usas modelo ideal.

9. Operaciones multicíclo / memoria ocupada (si las añades)
Si algún día pones MUL/DIV de varias etapas o caches con “busy”, 
propaga stallF/D/E mientras busy=1, pero 
dejando que branch_taken tenga prioridad para redirigir PC.
