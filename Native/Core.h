#ifdef __cplusplus
extern "C" {
#endif
const char *ob_moves(const char *fen, const char *move);
const char *ob_engine(const char *network,const char *position,int ms,int depth);
void ob_stop(void);
#ifdef __cplusplus
}
#endif
