package efsw;

/** Error codes returned by `Efsw.addWatch`. */
enum abstract EfswError(Int) from Int to Int {

    var FILE_NOT_FOUND = -1;

    /** The folder is already watched. */
    var FILE_REPEATED = -2;

    var FILE_OUT_OF_SCOPE = -3;

    var FILE_NOT_READABLE = -4;

    /** A folder on a remote file system: the notifications cannot be relied on. */
    var FILE_REMOTE = -5;

    var WATCHER_FAILED = -6;

    var UNSPECIFIED = -7;

    /** Overlaps a recursive watch in a way the backend of the system cannot follow. */
    var FILE_OVERLAPPING = -8;

}
