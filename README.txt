Per executar projecte:
    Ctrl + Shift + B --> JSON - Run task: compilar → simular → obrir GTKWave

TODO:
    - CHECKS:


    - INSTRUCCIONES:
Optional instructions: // Estas ya estan mas related con la memoria virtual asi que si eso mirarlo al final
    - MOV rm0, dst: encoded as M-type, src1=0, offset=0
    - TLBWRITE r0,r1: encoded as B-type: src1=r0, src2=r1, offsetLo=0 for ITLB, offsetLo=1 for DTLB
    - IRET: encoded as B-type: src1=0, src2=0, offsethi=0, offsetlo=0

    - PIPELINE BASICS:
1. Artificially make the MUL instruction take 5 execution stages.
So the minimal pipeline for it would be:
F, D, M1, M2, M3, M4, M5, WB

2. ROB + Store Buffer


    - CACHES:
Todo lo del power