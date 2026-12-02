package efsw;

/** What happened to a file or a folder, as given by `Efsw.pollEvents`. */
enum abstract EfswAction(Int) from Int to Int {

    /** Created, or moved in. */
    var ADD = 1;

    /** Deleted, or moved out. */
    var DELETE = 2;

    var MODIFIED = 3;

    /** Renamed within its folder: the previous name is in `oldNames`. */
    var MOVED = 4;

}
