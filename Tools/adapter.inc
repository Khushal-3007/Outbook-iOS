#include "bitboard.h"
#include "endgame.h"
#include "psqt.h"
#include <chrono>
#include <mutex>
namespace Stockfish {
namespace Eval {extern std::string currentEvalFileName;}

// Called only while the engine is running. The caller owns context until the
// Stockfish worker joins. Keep all output for the original final MultiPV parse.
using ProgressCallback = void (*)(void*, const char*);
class SearchBuffer final : public std::stringbuf {
    ProgressCallback callback;
    void* context;
    std::size_t consumed = 0;
    std::chrono::steady_clock::time_point next{};
public:
    SearchBuffer(ProgressCallback fn, void* ptr) : callback(fn), context(ptr) {}
    int sync() override {
        if (!callback || !pbase() || !pptr()) return 0;
        const auto now = std::chrono::steady_clock::now();
        if (now < next) return 0;
        const auto end = static_cast<std::size_t>(pptr() - pbase());
        if (end <= consumed || pbase()[end-1] != '\n') return 0;
        std::string chunk(pbase()+consumed, end-consumed);
        consumed = end;
        if (chunk.find(" multipv 1 ") != std::string::npos) {
            next = now + std::chrono::milliseconds(110);
            callback(context, chunk.c_str());
        }
        return 0;
    }
};

static std::mutex searchLock;
static std::string runningSearch;
extern "C" void ob_cancel_search(const char* request) {
    std::lock_guard<std::mutex> lock(searchLock);
    if (!runningSearch.empty() && (!request || runningSearch == request)) Threads.stop=true;
}
extern "C" void ob_stop(){ob_cancel_search(nullptr);}
extern "C" const char *ob_engine_stream(const char *network,const char *input,int ms,int depth,
                                        const char *request,ProgressCallback callback,void *context){
 static bool initialized=false;
 static string output;
 if(!initialized){
 UCI::init(Options);Tune::init();PSQT::init();Bitboards::init();Position::init();Bitbases::init();Endgames::init();
 Threads.set(1);Search::clear();
 Options["EvalFile"]=string(network);
 Options["MultiPV"]=string("3");
 initialized=true;
 }
 if(Eval::currentEvalFileName!=network)return "";
 Position pos;
 StateListPtr states(new deque<StateInfo>(1));
 istringstream path(input), params("movetime "+to_string(ms)+" depth "+to_string(depth));
 position(pos,path,states);
 SearchBuffer buffer(callback,context);
 auto old=cout.rdbuf(&buffer);
 {
 std::lock_guard<std::mutex> lock(searchLock);
 go(pos,params,states);
 runningSearch=request;
 }
 Threads.main()->wait_for_search_finished();
 {
 std::lock_guard<std::mutex> lock(searchLock);
 runningSearch.clear();
 }
 cout.rdbuf(old);
 output=buffer.str();
 return output.c_str();
}
extern "C" const char *ob_engine(const char *network,const char *input,int ms,int depth){
 return ob_engine_stream(network,input,ms,depth,"legacy",nullptr,nullptr);
}
}
