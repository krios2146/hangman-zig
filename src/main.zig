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

    std.debug.print("{}", .{randomIdx});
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
