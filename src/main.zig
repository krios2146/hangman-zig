const std = @import("std");

const fileLimit = 1024 * 1024;
const randomSeed = 1488;
const wordsFilePath = "words.txt";

const FileLines = struct {
    buffer: []const u8,
    lines: [][]const u8,

    fn deinit(self: FileLines, allocator: std.mem.Allocator) void {
        allocator.free(self.buffer);
        allocator.free(self.lines);
    }
};

const GameState = struct {
    word: []const u8,
    wordMask: []u8,
    mistakes: u3,
    guessedLetters: std.AutoHashMap(u8, void),

    fn deinit(self: *GameState, allocator: std.mem.Allocator) void {
        self.guessedLetters.deinit();
        allocator.free(self.wordMask);
    }

    pub fn format(self: *const GameState, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("word={s} mistakes={} mask={s} guessedLetters=[ ", .{ self.word, self.mistakes, self.wordMask });
        var it = self.guessedLetters.keyIterator();
        while (it.next()) |letter| {
            try writer.print("{c} ", .{letter.*});
        }
        try writer.print("]", .{});
    }
};

const AsciiArtLine = enum([]const u8) {
    beam = "  +---+\n",
    rope = "  |   |\n",
    head = "  0   |\n",
    body = "  |   |\n",
    bodyLeft = " /|   |\n",
    bodyFull = " /|\\  |\n",
    legsLeft = " /    |\n",
    legsFull = " / \\  |\n",
    post = "      |\n",
    base = "=========\n",
};

const HangmanStage = enum([]const u8) {
    const line = AsciiArtLine;

    zero = line.beam ++ line.rope ++ (line.post ** 4) ++ line.base,
    one = line.beam ++ line.rope ++ line.head ++ (line.post ** 3) ++ line.base,
    two = line.beam ++ line.rope ++ line.head ++ line.body ++ (line.post ** 2) ++ line.base,
    three = line.beam ++ line.rope ++ line.head ++ line.bodyLeft ++ (line.post ** 2) ++ line.base,
    four = line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ (line.post ** 2) ++ line.base,
    five = line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ line.legsLeft ++ line.post ++ line.base,
    six = line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ line.legsFull ++ line.post ++ line.base,
};

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var xoshiro = std.Random.DefaultPrng.init(randomSeed);
    const random = xoshiro.random();

    var da = std.heap.DebugAllocator(.{}).init;
    defer _ = da.deinit();

    const allocator = da.allocator();

    const fileLines = try readLinesFromFile(io, allocator, wordsFilePath);
    defer fileLines.deinit(allocator);

    const randomIdx = getRandomIndex(random, fileLines.lines);

    const word = fileLines.lines[randomIdx];
    const wordMask = try allocator.alloc(u8, word.len);
    @memset(wordMask, '*');

    var gameState = GameState{
        .word = word,
        .guessedLetters = std.AutoHashMap(u8, void).init(allocator),
        .mistakes = 0,
        .wordMask = wordMask,
    };

    defer gameState.deinit(allocator);

    std.debug.print("{f}\n", .{gameState});
}

fn getRandomIndex(r: std.Random, slice: anytype) usize {
    return r.uintLessThan(usize, slice.len);
}

fn readLinesFromFile(io: std.Io, allocator: std.mem.Allocator, filePath: []const u8) !FileLines {
    const buffer = try std.Io.Dir.cwd().readFileAlloc(
        io,
        filePath,
        allocator,
        std.Io.Limit.limited(fileLimit),
    );

    var iterator = std.mem.splitScalar(u8, buffer, '\n');

    var words = std.ArrayList([]const u8).empty;

    while (iterator.next()) |word| {
        if (word.len == 0) {
            continue;
        }
        try words.append(allocator, word);
    }

    return FileLines{ .lines = try words.toOwnedSlice(allocator), .buffer = buffer };
}
