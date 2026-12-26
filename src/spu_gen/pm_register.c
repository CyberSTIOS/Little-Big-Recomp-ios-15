#include "spu_workload.h"
extern void spu_begin_image(int);
extern void pm_wws_spu_func_00000A00(void*);
extern void pm_wws_spu_recomp_register(void);
__attribute__((constructor)) static void lbp_pm_register(void){spu_begin_image(100);pm_wws_spu_recomp_register();spu_workload_register_img(0x2F1EDFB4D542EC8DULL,pm_wws_spu_func_00000A00,100,"pm_wws");spu_begin_image(0);}
