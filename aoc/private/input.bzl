"""stuff"""

COUNT_DAYS = {
    2026: 12,
    2025: 12,
    2024: 25,
    2023: 25,
    2019: 25,
}

# Years whose days are still unlocking. Remove a year once all its days are out.
IN_PROGRESS_YEARS = [2026]

input_url_base = "https://adventofcode.com/{0}/day/{1}/input"

_SAMPLE_ROOT = Label("//aoc/private/sample_input:BUILD.bazel")

def _sample_files(day_dir):
    if not day_dir.exists:
        return []
    return sorted([
        f.basename
        for f in day_dir.readdir()
        if f.basename.startswith("sample") and f.basename.endswith(".txt")
    ])

def spoke_name(hub_name, year, day):
    """Name of the repo that holds one day's puzzle input."""
    return "{0}_{1}_day{2}".format(hub_name, year, day)

def selected_years(use_years):
    """COUNT_DAYS limited to `use_years`. An empty list selects every year."""
    if len(use_years) > 0:
        return {year: days for year, days in COUNT_DAYS.items() if year in use_years}
    return COUNT_DAYS

def _day_input_impl(rctx):
    # watch = "no": a rotated cookie does not refetch inputs already downloaded.
    cookie = rctx.read(rctx.attr.cookie_file, watch = "no").strip()
    result = rctx.download(
        url = input_url_base.format(rctx.attr.year, rctx.attr.day),
        headers = {"Cookie": cookie},
        output = "input.txt",
        allow_fail = True,
    )
    if not result.success:
        # A failed fetch is not cached, so the next build retries it.
        fail(("Could not download the {0} day {1} input. Either the day has " +
              "not unlocked yet, the session cookie in {2} is invalid or " +
              "expired, or adventofcode.com is unreachable.").format(
            rctx.attr.year,
            rctx.attr.day,
            rctx.attr.cookie_file,
        ))
    rctx.file(
        "BUILD.bazel",
        'exports_files(["input.txt"], visibility = ["//visibility:public"])\n',
    )

day_input = repository_rule(
    doc = "Downloads the puzzle input for one day. Fetched only when a build needs it.",
    attrs = {
        "cookie_file": attr.label(
            mandatory = True,
            allow_single_file = True,
        ),
        "day": attr.int(mandatory = True),
        "year": attr.int(mandatory = True),
    },
    implementation = _day_input_impl,
)

def _hub_impl(rctx):
    sample_root = rctx.path(_SAMPLE_ROOT).dirname
    rctx.watch_tree(sample_root)
    for year, day_count in selected_years(rctx.attr.use_years).items():
        year_dir = sample_root.get_child(str(year))
        year_labels = []
        for day in range(1, day_count + 1):
            path = "{0}/day{1}".format(year, day)
            day_dir = year_dir.get_child("day{0}".format(day))

            # A day of a year still in progress exists only once it has a
            # sample directory. Adding one is the "day is unlocked" signal.
            if year in IN_PROGRESS_YEARS and not day_dir.exists:
                continue

            # Copy rather than alias: the file has to sit in this repo so its
            # runfiles path stays <hub>/<year>/day<n>/input.txt.
            build = [
                'package(default_visibility = ["//visibility:public"])',
                "genrule(",
                '    name = "input",',
                '    srcs = ["@{0}//:input.txt"],'.format(
                    spoke_name(rctx.attr.hub_name, year, day),
                ),
                '    outs = ["input.txt"],',
                '    cmd = "cp $< $@",',
                ")",
            ]
            year_labels.append("//{0}:input".format(path))

            for filename in _sample_files(day_dir):
                target = filename.removesuffix(".txt")
                rctx.symlink(day_dir.get_child(filename), "{0}/{1}".format(path, filename))
                build.append(
                    'filegroup(name = "{0}", srcs = ["{1}"])'.format(
                        target,
                        filename,
                    ),
                )
                year_labels.append("//{0}:{1}".format(path, target))
            rctx.file("{0}/BUILD.bazel".format(path), "\n".join(build) + "\n")

        rctx.file(
            "{0}/BUILD.bazel".format(year),
            "\n".join([
                'package(default_visibility = ["//visibility:public"])',
                "filegroup(",
                '    name = "files",',
                "    srcs = [",
            ] + ['        "{0}",'.format(label) for label in year_labels] + [
                "    ],",
                ")",
            ]) + "\n",
        )

input_repo = repository_rule(
    doc = "Hub repo. Makes no network requests; each day's input comes from its `day_input` repo.",
    attrs = {
        "hub_name": attr.string(
            doc = "apparent name of this repo, used to name the per-day repos",
            mandatory = True,
        ),
        "use_years": attr.int_list(
            doc = "only use specific years",
            default = [],
        ),
    },
    implementation = _hub_impl,
)
