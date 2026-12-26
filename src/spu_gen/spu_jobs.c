#include "spu_workload.h"
extern void spu_begin_image(int);
extern void job_7B3280_spu_func_00000000(void*);
extern void job_7B3280_spu_recomp_register(void);
__attribute__((constructor)) static void lbp_spu_jobs_register(void){spu_begin_image(300);job_7B3280_spu_recomp_register();spu_workload_register_img(0x88AF0434E4D04583ULL,job_7B3280_spu_func_00000000,300,"job_7B3280");spu_begin_image(0);}
