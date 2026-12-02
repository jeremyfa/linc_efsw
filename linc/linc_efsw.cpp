#include <hxcpp.h>
#include "./linc_efsw.h"

#include <efsw/efsw.hpp>

#include <condition_variable>
#include <deque>
#include <mutex>
#include <string>

namespace linc {

    namespace efsw {

        struct Event {
            int watchId;
            int action;
            std::string directory;
            std::string name;
            std::string oldName;
        };

        // Held only for a few instructions, and never across a change of
        // GC zone: a thread that leaves a free zone can stop there for a
        // collection, and must not hold this mutex then, or a thread waiting
        // for it would keep the collection from starting.
        static std::mutex mutex;
        static std::condition_variable condition;
        static std::deque<Event> events;
        static bool interrupted = false;

        // Called by efsw on its own thread: the event is only queued, Haxe
        // code reads it later with pollEvents.
        class Listener : public ::efsw::FileWatchListener {
            public:
            void handleFileAction(::efsw::WatchID watchId, const std::string &directory, const std::string &name, ::efsw::Action action, const std::string &oldName) override {
                {
                    std::lock_guard<std::mutex> lock(mutex);
                    events.push_back({ (int)watchId, (int)action, directory, name, oldName });
                }
                condition.notify_all();
            }
        };

        static ::efsw::FileWatcher *watcher = nullptr;
        static Listener *listener = nullptr;
        static std::mutex watcherMutex;

        // Created on first use, never destroyed: its thread lives as long
        // as the process.
        static ::efsw::FileWatcher *sharedWatcher() {
            std::lock_guard<std::mutex> lock(watcherMutex);
            if (watcher == nullptr) {
                listener = new Listener();
                watcher = new ::efsw::FileWatcher();
                watcher->followSymlinks(false);
                watcher->allowOutOfScopeLinks(false);
                watcher->watch();
            }
            return watcher;
        }

        // addWatch and removeWatch can take a while (inotify walks the whole
        // tree of a recursive watch, removing a watch waits for the thread
        // of efsw): the calling thread leaves the GC meanwhile, so that a
        // collection asked by another thread never waits for them. Nothing
        // of Haxe is touched inside the zone.

        int addWatch(::String directory, bool recursive) {
            std::string path(directory.utf8_str());
            hx::EnterGCFreeZone();
            ::efsw::WatchID id = sharedWatcher()->addWatch(path, listener, recursive);
            hx::ExitGCFreeZone();
            return (int)id;
        }

        void removeWatch(int watchId) {
            if (watchId <= 0) return;
            hx::EnterGCFreeZone();
            sharedWatcher()->removeWatch((::efsw::WatchID)watchId);
            hx::ExitGCFreeZone();
        }

        ::String lastError() {
            std::string text = ::efsw::Errors::Log::getLastErrorLog();
            return ::String::create(text.c_str(), (int)text.size());
        }

        bool waitEvents(int timeoutMs) {
            bool result;
            hx::EnterGCFreeZone();
            {
                std::unique_lock<std::mutex> lock(mutex);
                auto ready = [] { return !events.empty() || interrupted; };
                if (timeoutMs < 0) condition.wait(lock, ready);
                else condition.wait_for(lock, std::chrono::milliseconds(timeoutMs), ready);
                interrupted = false;
                result = !events.empty();
            }
            hx::ExitGCFreeZone();
            return result;
        }

        void interrupt() {
            {
                std::lock_guard<std::mutex> lock(mutex);
                interrupted = true;
            }
            condition.notify_all();
        }

        int pendingCount() {
            std::lock_guard<std::mutex> lock(mutex);
            return (int)events.size();
        }

        int pollEvents(::Array<int> watchIds, ::Array<int> actions, ::Array< ::String > directories, ::Array< ::String > names, ::Array< ::String > oldNames) {
            std::deque<Event> taken;
            {
                std::lock_guard<std::mutex> lock(mutex);
                taken.swap(events);
            }
            // Haxe objects are made out of the lock
            for (const Event &event : taken) {
                watchIds->push(event.watchId);
                actions->push(event.action);
                directories->push(::String::create(event.directory.c_str(), (int)event.directory.size()));
                names->push(::String::create(event.name.c_str(), (int)event.name.size()));
                oldNames->push(::String::create(event.oldName.c_str(), (int)event.oldName.size()));
            }
            return (int)taken.size();
        }

    }

}
