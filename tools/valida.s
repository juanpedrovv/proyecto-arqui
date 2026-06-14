# Validacion del ensamblador contra encodings conocidos del libro (Fig. 7.65)
        addi x2, x0, 5        # 00500113
        addi x3, x0, 12       # 00C00193
        addi x7, x3, -9       # FF718393
        or   x4, x7, x2       # 0023E233
        and  x5, x3, x4       # 0041F2B3
        add  x5, x5, x4       # 004282B3
        sub  x7, x7, x2       # 402383B3
        sw   x7, 84(x3)       # 0471AA23
        lw   x2, 96(x0)       # 06002103
