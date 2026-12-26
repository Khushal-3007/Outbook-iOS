#include "bitboard.h"
#include "endgame.h"
#include "psqt.h"
#include <atomic>
namespace Stockfish {
namespace Eval {extern std::string currentEvalFileName;}
static atomic<bool> running{false};
extern "C" void ob_stop(){if(running.load()) Threads.stop=true;}
extern "C" const char *ob_engine(const char *network,const char *input,int ms,int depth){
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
 ostringstream buffer;
 auto old=cout.rdbuf(buffer.rdbuf());
 go(pos,params,states);
 running=true;
 Threads.main()->wait_for_search_finished();
 running=false;
 cout.rdbuf(old);
 output=buffer.str();
 return output.c_str();
}
}
