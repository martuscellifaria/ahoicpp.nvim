local fs = require("ahoicpp.utils")
local templates = require("ahoicpp.templates")
local config = require("ahoicpp.config")

local M = {}

function M.create_class(class_name, output_dir)
	local sep = package.config:sub(1, 1)
	local header_path = output_dir .. sep .. class_name .. ".h"
	local header_template = templates.get_header_template()
	header_template = header_template:gsub("{{MODULE_NAME}}", class_name)
	local ok = fs.write_file(header_path, header_template)
	if ok then
		vim.cmd("edit " .. header_path)
	end

	local cpp_path = output_dir .. sep .. class_name .. ".cpp"
	local cpp_template = templates.get_cpp_template()
	cpp_template = cpp_template:gsub("{{MODULE_NAME}}", class_name)
	ok = fs.write_file(cpp_path, cpp_template)
	if ok then
		vim.cmd("edit " .. cpp_path)
	end
end

function M.create_main(main_name, use_qt)
	local sep = package.config:sub(1, 1)
	local app_path = "." .. sep .. "App" .. sep .. "src"
	fs.create_dir(app_path)
	fs.create_dir("." .. sep .. "externals")
	fs.write_file("." .. sep .. "externals" .. sep .. "README.md", templates.get_externals_readme())
	local readme_template = templates.get_readme_template()
	readme_template = readme_template:gsub("{{PROJECT_NAME}}", main_name)
	fs.write_file("." .. sep .. "README.md", readme_template)

	local project_json_template = templates.get_project_json_template()
	if vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1 then
		project_json_template = project_json_template:gsub("{{PROJECT_NAME}}", main_name .. ".exe")
	else
		project_json_template = project_json_template:gsub("{{PROJECT_NAME}}", main_name)
	end
	if use_qt then
		project_json_template = project_json_template:gsub('"use_qt6": false', '"use_qt6": true')
	end
	fs.write_file("." .. sep .. "ahoicpp_project.json", project_json_template)

	local cpp_version = config.options.cpp_version
	if not vim.list_contains(config.cpp_supported_versions, cpp_version) then
		vim.notify("Version " .. cpp_version .. " does not exist. Defaulting to C++ 23.", vim.log.levels.WARN)
		cpp_version = 23
	end
	local main_path = app_path .. sep .. main_name .. ".cpp"
	if use_qt then
		local qt_main_file = templates.get_main_template_qt()
		qt_main_file = qt_main_file:gsub("{{PROJECT_NAME}}", main_name)
		fs.write_file(main_path, qt_main_file)
		local qml_path = "." .. sep .. "App" .. sep .. "qml"
		fs.create_dir(qml_path)
		local qml_main_path = qml_path .. sep .. "Main.qml"
		local main_qml_file = templates.get_main_qml_template_qt()
		main_qml_file = main_qml_file:gsub("{{PROJECT_NAME}}", main_name)
		fs.write_file(qml_main_path, main_qml_file)
	else
		fs.write_file(main_path, templates.get_main_template(cpp_version))
	end
	vim.cmd("edit " .. main_path)

	fs.write_file("." .. sep .. "App" .. sep .. "version.c.in", templates.get_version_c_in())
	fs.write_file("." .. sep .. "App" .. sep .. "version.h.in", templates.get_version_h_in())
	fs.write_file("." .. sep .. "App" .. sep .. "version.rc.in", templates.get_version_rc_in())

	fs.write_file("." .. sep .. ".gitignore", templates.get_gitignore())
	fs.write_file("." .. sep .. ".clangd", templates.get_clangd_template())
	fs.write_file("." .. sep .. ".clang-format", templates.get_clang_format_template())
	fs.write_file(
		"." .. sep .. "AhoiCppProject.cmake",
		"# Created automagically by AhoiCpp. Please do not modify this file."
	)

	local cmake_template = templates.get_parent_cmake_template()
	cmake_template = cmake_template:gsub("{{PROJECT_NAME}}", main_name)
	fs.write_file("." .. sep .. "CMakeLists.txt", cmake_template)

	fs.write_file(
		"." .. sep .. "App" .. sep .. "AhoiCppSubdirs.cmake",
		"# Created automagically by AhoiCpp. Please do not modify this file."
	)
	fs.write_file("." .. sep .. "AhoiCppExternals.cmake", templates.get_ahoi_externals_template())

	if use_qt then
		cmake_template = templates.get_app_cmake_template_qt()
	else
		cmake_template = templates.get_app_cmake_template()
	end
	cmake_template = cmake_template:gsub("{{PROJECT_NAME}}", main_name)
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	fs.write_file("." .. sep .. "App" .. sep .. "CMakeLists.txt", cmake_template)

	fs.write_file("." .. sep .. "build.py", templates.get_buildscript())
	fs.create_dir("." .. sep .. "cmake")
	fs.write_file("." .. sep .. "Dockerfile", templates.get_cross_compile_dockerfile_template())

	cmake_template = templates.get_toolchain_x86_64_linux()
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	fs.write_file("." .. sep .. "cmake" .. sep .. "toolchain-x86_64-linux.cmake", cmake_template)

	cmake_template = templates.get_toolchain_aarch64_linux()
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	fs.write_file("." .. sep .. "cmake" .. sep .. "toolchain-aarch64-linux.cmake", cmake_template)

	cmake_template = templates.get_toolchain_x86_64_windows()
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	fs.write_file("." .. sep .. "cmake" .. sep .. "toolchain-windows-x86_64.cmake", cmake_template)

	cmake_template = templates.get_toolchain_aarch64_windows()
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	fs.write_file("." .. sep .. "cmake" .. sep .. "toolchain-windows-arm64.cmake", cmake_template)

	fs.write_file("." .. sep .. "start_devcontainer.sh", templates.get_start_devcontainer_script())
	fs.write_file(
		"." .. sep .. "cross_compile_in_devcontainer.sh",
		templates.get_cross_compile_in_devcontainer_script()
	)

	if config.options.autocompile_on_create then
		require("ahoicpp.build").compile()
	end

	if config.options.git_init then
		vim.system({ "git", "init" }, {}, function(obj)
			vim.schedule(function()
				if obj.code == 0 then
					vim.system({ "git", "symbolic-ref", "HEAD", "refs/heads/main" }, {}, function(obj2)
						vim.schedule(function()
							if obj2.code == 0 then
								vim.notify(
									"Successfully started a git repository at the root directory.",
									vim.log.levels.INFO
								)
							else
								vim.system({ "git", "branch", "-m", "master", "main" }, {}, function(obj3)
									vim.schedule(function()
										vim.notify(
											"Successfully started a git repository at the root directory.",
											vim.log.levels.INFO
										)
									end)
								end)
							end
						end)
					end)
				else
					vim.notify("Failed to start repository. Do you have git installed?", vim.log.levels.ERROR)
				end
			end)
		end)
	end
end
function M.create_module(module_name, parent_directory_name, use_qt6)
	local sep = package.config:sub(1, 1)

	if not fs.dir_exists("." .. sep .. parent_directory_name) then
		fs.create_dir("." .. sep .. parent_directory_name)
	end

	local modules_path = "."
		.. sep
		.. parent_directory_name
		.. sep
		.. module_name
		.. sep
		.. "include"
		.. sep
		.. module_name
	fs.create_dir(modules_path)
	fs.create_dir("." .. sep .. parent_directory_name .. sep .. module_name .. sep .. "src")

	local cmake_path = "." .. sep .. parent_directory_name .. sep .. "CMakeLists.txt"
	local parent_cmake_content = fs.read_file(cmake_path) or ""
	if not string.find(parent_cmake_content, "add_subdirectory(" .. module_name .. ")", 1, true) then
		fs.append_file(cmake_path, "add_subdirectory(" .. module_name .. ")\n")
	end

	cmake_path = "." .. sep .. parent_directory_name .. sep .. module_name .. sep .. "CMakeLists.txt"
	local cpp_version = config.options.cpp_version
	if not vim.list_contains(config.cpp_supported_versions, cpp_version) then
		vim.notify("Version " .. cpp_version .. " does not exist. Defaulting to C++ 23.", vim.log.levels.WARN)
		cpp_version = 23
	end

	-- TODOS open ahoicpp_project.json, look after use_qt6 and then if true ask if the module a qt module is.
	-- If so, add the cmakelists with qt6
	local cmake_template = templates.get_module_cmake_template()
	if use_qt6 then
		cmake_template = templates.get_module_cmake_template_with_qt6()
	end
	cmake_template = cmake_template:gsub("{{MODULE_NAME}}", module_name)
	cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
	if config.options.add_tests then
		cmake_template = cmake_template .. "add_subdirectory(test)"
	end
	fs.write_file(cmake_path, cmake_template)

	if config.options.add_tests then
		local test_path = "." .. sep .. parent_directory_name .. sep .. module_name .. sep .. "test"
		fs.create_dir(test_path)
		cmake_template = templates.get_test_cmake_template()
		cmake_template = cmake_template:gsub("{{MODULE_NAME}}", module_name)
		cmake_template = cmake_template:gsub("{{CPP_VERSION}}", cpp_version)
		fs.write_file(test_path .. sep .. "CMakeLists.txt", cmake_template)
		local test_cpp_template = templates.get_test_cpp_template()
		test_cpp_template = test_cpp_template:gsub("{{MODULE_NAME}}", module_name)
		fs.write_file(test_path .. sep .. module_name .. "Test.cpp", test_cpp_template)
	end

	local header_path = "."
		.. sep
		.. parent_directory_name
		.. sep
		.. module_name
		.. sep
		.. "include"
		.. sep
		.. module_name
		.. sep
		.. module_name
		.. ".h"
	local header_template = templates.get_header_template()
	if use_qt6 then
		header_template = templates.get_header_template_with_qt6()
	end
	header_template = header_template:gsub("{{MODULE_NAME}}", module_name)
	local ok = fs.write_file(header_path, header_template)
	if ok then
		vim.cmd("edit " .. header_path)
	end

	local cpp_path = "."
		.. sep
		.. parent_directory_name
		.. sep
		.. module_name
		.. sep
		.. "src"
		.. sep
		.. module_name
		.. ".cpp"
	local cpp_template = templates.get_cpp_template()
	if use_qt6 then
		cpp_template = templates.get_cpp_template_with_qt6()
	end
	cpp_template = cpp_template:gsub("{{MODULE_NAME}}", module_name)
	ok = fs.write_file(cpp_path, cpp_template)
	if ok then
		vim.cmd("edit " .. cpp_path)
	end

	if fs.file_exists("." .. sep .. "AhoiCppProject.cmake") then
		local parent_cmake_text = fs.read_file("." .. sep .. "AhoiCppProject.cmake")
		if parent_cmake_text then
			if not string.find(parent_cmake_text, "add_subdirectory(" .. parent_directory_name .. ")", 1, true) then
				parent_cmake_text = parent_cmake_text .. "\nadd_subdirectory(" .. parent_directory_name .. ")"
				fs.update_file("." .. sep .. "AhoiCppProject.cmake", parent_cmake_text)
			end
		end
	end

	if fs.file_exists("." .. sep .. "App" .. sep .. "AhoiCppSubdirs.cmake") then
		local subdirs_text = fs.read_file("." .. sep .. "App" .. sep .. "AhoiCppSubdirs.cmake")
		if subdirs_text then
			if
				not string.find(
					subdirs_text,
					"target_link_libraries(${PROJECT_NAME} PRIVATE " .. module_name .. ")",
					1,
					true
				)
			then
				subdirs_text = subdirs_text .. "\ntarget_link_libraries(${PROJECT_NAME} PRIVATE " .. module_name .. ")"
				fs.update_file("." .. sep .. "App" .. sep .. "AhoiCppSubdirs.cmake", subdirs_text)
			end
		end
	end

	if config.options.autocompile_on_create then
		vim.defer_fn(function()
			require("ahoicpp.build").compile()
		end, 50)
	end
end

return M
