const std = @import("std");

const fileLimit = 1024 * 1024;
const randomSeed = 1488;

pub fn main(init: std.process.Init) !void {
    const io = init.io;

    var xoshiro = std.Random.DefaultPrng.init(randomSeed);
    const random = xoshiro.random();

    var da = std.heap.DebugAllocator(.{}).init;
    defer _ = da.deinit();

    const allocator = da.allocator();

    const wordsBuffer = try std.Io.Dir.cwd().readFileAlloc(io, "words.txt", allocator, std.Io.Limit.limited(fileLimit));
    defer allocator.free(wordsBuffer);

    var iterator = std.mem.splitScalar(u8, wordsBuffer, '\n');

    var words = std.ArrayList([]const u8).empty;
    defer words.deinit(allocator);

    while (iterator.next()) |word| {
        if (word.len == 0) {
            continue;
        }
        try words.append(allocator, word);
    }

    const randomIdx = getRandomIndex(random, words.items);

    std.debug.print("{}", .{randomIdx});
}

fn getRandomIndex(r: std.Random, slice: anytype) usize {
    return r.uintLessThan(usize, slice.len);
}
