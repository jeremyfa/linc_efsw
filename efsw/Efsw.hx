package efsw;

/**
 * Bindings to efsw (https://github.com/SpartanJ/efsw): folder watching with
 * the notifications of the system (FSEvents on macOS, ReadDirectoryChangesW
 * on Windows, inotify on Linux).
 *
 * One watcher is shared by the whole process and runs on a thread of its
 * own. Its events are queued: a thread waits for them with `waitEvents`,
 * then any thread takes them with `pollEvents`. No Haxe code is called from
 * the thread of efsw.
 */
@:keep
@:include('linc_efsw.h')
#if !display
@:build(linc.Linc.touch())
@:build(linc.Linc.xml('efsw'))
#end
extern class Efsw {

    /**
     * Starts watching `directory`, and its subfolders when `recursive`.
     * Returns the id of the watch (> 0), or an error code (< 0, see
     * `EfswError`, and `lastError()` for its text).
     */
    @:native('linc::efsw::addWatch')
    static function addWatch(directory:String, recursive:Bool):Int;

    /** Ends the watch with this id. */
    @:native('linc::efsw::removeWatch')
    static function removeWatch(watchId:Int):Void;

    /** The text of the last error, empty if none. */
    @:native('linc::efsw::lastError')
    static function lastError():String;

    /**
     * Blocks until an event is waiting, `interrupt()` is called, or
     * `timeoutMs` elapsed (a negative value waits without limit). Returns
     * true when events are waiting. Never call it on the main thread.
     */
    @:native('linc::efsw::waitEvents')
    static function waitEvents(timeoutMs:Int):Bool;

    /** Makes a `waitEvents` under way, or the next one, return at once. */
    @:native('linc::efsw::interrupt')
    static function interrupt():Void;

    /** Number of events waiting. */
    @:native('linc::efsw::pendingCount')
    static function pendingCount():Int;

    /**
     * Moves the waiting events to the given arrays (one entry per event in
     * each of them) and returns how many were added. `directories` end with
     * a path separator, `names` are relative to them. `oldNames` is only set
     * for `EfswAction.MOVED`.
     */
    @:native('linc::efsw::pollEvents')
    static function pollEvents(watchIds:Array<Int>, actions:Array<Int>, directories:Array<String>, names:Array<String>, oldNames:Array<String>):Int;

}
