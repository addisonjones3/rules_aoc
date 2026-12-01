load("//aoc:defs.bzl", "day_input", "input_repo")
load("//aoc/private:input.bzl", "selected_years", "spoke_name")

input_hub = tag_class(
    attrs = {
        "cookie_file": attr.label(
            mandatory = True,
        ),
        "hub_name": attr.string(
            default = "aoc_files",
        ),
        "use_years": attr.int_list(
            doc = "only use specific years",
        ),
    },
)

def _aoc_puzzle_input_impl(module_ctx):
    hub_names = []
    for mod in module_ctx.modules:
        for hub in mod.tags.input_hub:
            hub_name = hub.hub_name
            hub_names.append(hub_name)

            # Declaring a repo costs nothing. Each one is fetched only when a
            # build reaches it through the hub.
            for year, day_count in selected_years(hub.use_years).items():
                for day in range(1, day_count + 1):
                    day_input(
                        name = spoke_name(hub_name, year, day),
                        cookie_file = hub.cookie_file,
                        year = year,
                        day = day,
                    )
            input_repo(name = hub_name, hub_name = hub_name, use_years = hub.use_years)

    return module_ctx.extension_metadata(
        root_module_direct_deps = hub_names,
        root_module_direct_dev_deps = [],
        reproducible = True,  # repo state is only a function of the lockfile
    )

aoc_puzzle_input = module_extension(
    implementation = _aoc_puzzle_input_impl,
    tag_classes = {"input_hub": input_hub},
)
