Per executar projecte:
    Ctrl + Shift + B --> JSON - Run task: compilar → simular → obrir GTKWave

INSTRUCCIONS: ADD, SUB, MUL, LDB, LDW, STB, STW, BEQ, JUMP  (whatever ISA you decide to use)

TODO: 
- Mirar bypasses al StoreBuffer

NOTES:
Para cache se ha eliminado el uso de imem y dmem
Se ha añdido a rtl icache, dcache, mem y arbiter
Se ha modificado fetch_stage y memory_stage
para adaptarse a las caches
Se ha modificado el top para conectar las caches a los stages.
Tambien se ha añadido mem_re en ctrl_t (isa_defs.svh) y su asignación en decode.
Es para hacer saber a la dcache cuando queremos hacer un load.

ICACHE:
    - Només mira direcció pc, no el contingut
    - fara mis cada 4 instruccions

IF HIT: oleee continue

IF MISS:
    - C1: es detecta miss, istall = 1, no hay todavia request a memoria
    - C2: Es fa request al arbiter, i aquest a la memoria, ic_req_valid = 1
        mem_req_valid = 1, mem_req_ready = 1 → handshake aquí 
        (si son dos miss seguides aixo pot durar més fins que que la memoria estigui disponible, mínim serà 1 cicle)
        Memoria latchea la request.
    - C3-12: Estem a memoria i comença el contador dels 10 cicles!
    - C13: mem_resp_valid = 1, envia resposta a arbiter, i arbiter a icache
    - C14: La linea esta carregada i ara es fa el fetch_stage amb normalitat.
C1, C2, C13 es overhead structural. La LAT de la memòria seguira sent de 10 cicles. C14 es un cop carregada la linea.

DCACHE:
STORE policy: Write-through & write-allocate --> actualitza memoria i dcache.
If miss (26 cycles):
    - C1: detecta miss + dstall = 1
    - C2: requesta al arbiter, i aquest a memoria, id_req_valid = 1
    - C3-C12: memoria 10 latency cicles
    - C13: mem_resp_valid = 1, envia resposta a arbiter, i arbiter a dcache
    - C14: dcache envia WRITE request a arbiter (dc_req_valid = 1, dc_req_is_write = 1)
            i arbiter a memoria (mem_req_valid = 1, mem_req_ready = 1) → handshake
    - C15-C24: memoria 10 latency cicles
    - C25: mem_resp_valid = 1 (ack del write)
    - C26: memory_stage.

If hit (14 cycles - esta carregada a la cache pero es fa la escritura igualment):
    - C1: es detecta miss, dstall = 1, no hay todavia request a memoria
    - C2: Es fa request al arbiter, i aquest a la memoria, dc_req_valid = 1
        mem_req_valid = 1, mem_req_ready = 1 → handshake aquí 
        (si son dos miss seguides aixo pot durar més fins que que la memoria estigui disponible, mínim serà 1 cicle)
        Memoria latchea la request.
    - C3-12: memoria 10 latency cicles
    - C13: mem_resp_valid = 1, envia resposta a arbiter, i arbiter a icache
    - C14: La linea esta carregada i ara es fa el fetch_stage amb normalitat.

LOAD:
IF HIT: oleeee owowowow continue

IF MISS: Same process as icache if miss


Politica de reemplazo (icache and dcache): Direct-mapped replacement (mira els index de les addreces addr[5:4])
