#ifdef __cplusplus
extern "C" {
#endif
const char *ob_moves(const char *fen, const char *move);
const char *ob_engine(const char *network,const char *position,int ms,int depth);
typedef void (*OBEngineProgress)(void *context, const char *info);
const char *ob_engine_stream(const char *network,const char *position,int ms,int depth,
                             const char *request,OBEngineProgress callback,void *context);
void ob_cancel_search(const char *request);
void ob_stop(void);
#ifdef __cplusplus
}
#endif
