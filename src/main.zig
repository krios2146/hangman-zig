const std = @import("std");

const fileLimit = 1024 * 1024;
const randomSeed = 1488;
const wordsFilePath = "words.txt";
const maxMistakes = 6;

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
        try writer.print("{s}\n", .{drawHangman(self.mistakes)});
        try writer.print("word={s} mistakes={} guessedLetters=[ ", .{ self.wordMask, self.mistakes });
        var it = self.guessedLetters.keyIterator();
        while (it.next()) |letter| {
            try writer.print("{c} ", .{letter.*});
        }
        try writer.print("]", .{});
    }
};

const AsciiArtLine = struct {
    const beam = "  +---+\n";
    const rope = "  |   |\n";
    const head = "  0   |\n";
    const body = "  |   |\n";
    const bodyLeft = " /|   |\n";
    const bodyFull = " /|\\  |\n";
    const legsLeft = " /    |\n";
    const legsFull = " / \\  |\n";
    const post = "      |\n";
    const base = "=========\n";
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

    var buf: [1024]u8 = undefined;
    var stdinReader = std.Io.File.stdin().reader(io, &buf);
    const reader = &stdinReader.interface;

    while (true) {
        std.debug.print("{f}\n", .{gameState});

        const line = reader.takeDelimiter('\n') catch {
            std.debug.print("Error reading from the stdin\n", .{});
            continue;
        } orelse {
            std.debug.print("Empty input\n", .{});
            continue;
        };
        if (line.len == 0) {
            std.debug.print("Empty input\n", .{});
            continue;
        }

        const char = line[0];

        if (!std.ascii.isAlphabetic(char)) {
            std.debug.print("Enter ascii letter\n", .{});
            continue;
        }

        if (gameState.guessedLetters.contains(char)) {
            std.debug.print("You already guessed that letter\n", .{});
            continue;
        }

        gameState.guessedLetters.put(char, {}) catch |err| {
            std.debug.print("Error: {}\n", .{err});
            continue;
        };

        var start: usize = 0;

        while (std.mem.findScalar(u8, gameState.word[start..], char)) |idx| {
            const pos = start + idx;
            start = pos + 1;
            gameState.wordMask[pos] = char;
        }

        if (start == 0) {
            gameState.mistakes = gameState.mistakes + 1;
        }

        if (gameState.mistakes == maxMistakes) {
            std.debug.print("You lost, word was: {s}\n", .{gameState.word});
            break;
        }

        if (std.mem.findScalar(u8, gameState.wordMask, '*') == null) {
            std.debug.print("You won\n", .{});
            break;
        }
    }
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

fn drawHangman(mistakes: usize) []const u8 {
    const line = AsciiArtLine;

    return switch (mistakes) {
        0 => line.beam ++ line.rope ++ (line.post ** 4) ++ line.base,
        1 => line.beam ++ line.rope ++ line.head ++ (line.post ** 3) ++ line.base,
        2 => line.beam ++ line.rope ++ line.head ++ line.body ++ (line.post ** 2) ++ line.base,
        3 => line.beam ++ line.rope ++ line.head ++ line.bodyLeft ++ (line.post ** 2) ++ line.base,
        4 => line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ (line.post ** 2) ++ line.base,
        5 => line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ line.legsLeft ++ line.post ++ line.base,
        else => line.beam ++ line.rope ++ line.head ++ line.bodyFull ++ line.legsFull ++ line.post ++ line.base,
    };
}
