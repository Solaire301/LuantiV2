if(NOT DEFINED PACKAGE_FILE OR NOT DEFINED TEST_ROOT OR
		NOT DEFINED GAME_ID OR NOT DEFINED USER_DATA_DIR_NAME OR
		NOT DEFINED EXECUTABLE_NAME)
	message(FATAL_ERROR "Missing game package smoke-test arguments")
endif()

file(REMOVE_RECURSE "${TEST_ROOT}")
file(MAKE_DIRECTORY "${TEST_ROOT}/app")

execute_process(
	COMMAND "${CMAKE_COMMAND}" -E tar xf "${PACKAGE_FILE}"
	WORKING_DIRECTORY "${TEST_ROOT}/app"
	RESULT_VARIABLE extract_result
	OUTPUT_VARIABLE extract_output
	ERROR_VARIABLE extract_error
)
if(NOT extract_result EQUAL 0)
	message(FATAL_ERROR "Could not extract game package: ${extract_output}${extract_error}")
endif()

file(GLOB_RECURSE package_files LIST_DIRECTORIES FALSE "${TEST_ROOT}/app/*")
set(game_executable "")
foreach(package_file IN LISTS package_files)
	get_filename_component(file_name "${package_file}" NAME)
	if("${file_name}" STREQUAL "${EXECUTABLE_NAME}")
		set(game_executable "${package_file}")
		break()
	endif()
endforeach()
if(game_executable STREQUAL "")
	message(FATAL_ERROR "The package does not contain ${EXECUTABLE_NAME}")
endif()

get_filename_component(bin_dir "${game_executable}" DIRECTORY)
get_filename_component(package_root "${bin_dir}" DIRECTORY)
if(NOT EXISTS "${package_root}/minetest.conf.default")
	message(FATAL_ERROR "The package is missing its default configuration")
endif()
if(NOT EXISTS "${package_root}/games/${GAME_ID}/game.conf")
	message(FATAL_ERROR "The package is missing game ID ${GAME_ID}")
endif()

set(appdata_dir "${TEST_ROOT}/appdata")
set(user_dir "${appdata_dir}/${USER_DATA_DIR_NAME}")
set(world_dir "${user_dir}/worlds/first-run")
set(smoke_mod_dir "${world_dir}/worldmods/package_smoke")
file(MAKE_DIRECTORY "${smoke_mod_dir}")
file(WRITE "${smoke_mod_dir}/mod.conf" "name = package_smoke\n")
file(WRITE "${smoke_mod_dir}/init.lua" [=[
local storage = minetest.get_mod_storage()
storage:set_string("first_run", "saved")
minetest.after(0.1, function()
	minetest.request_shutdown("package smoke test complete", false, 0)
end)
]=])

if(WIN32)
	set(user_path_env "APPDATA=${appdata_dir}")
else()
	set(user_path_env "MINETEST_USER_PATH=${user_dir}")
	file(COPY "${package_root}/games/${GAME_ID}" DESTINATION "${user_dir}/games")
endif()

execute_process(
	COMMAND "${CMAKE_COMMAND}" -E env "${user_path_env}"
		"${game_executable}" --server --gameid "${GAME_ID}"
		--world "${world_dir}" --quiet --logfile "${TEST_ROOT}/server.log"
	TIMEOUT 60
	RESULT_VARIABLE server_result
	OUTPUT_VARIABLE server_output
	ERROR_VARIABLE server_error
)
if(NOT "${server_result}" STREQUAL "0")
	file(READ "${TEST_ROOT}/server.log" server_log)
	message(FATAL_ERROR
		"Packaged game first-run test failed (${server_result}):\n"
		"${server_output}${server_error}\n${server_log}")
endif()

set(mod_storage_db "${world_dir}/mod_storage.sqlite")
set(mod_storage_file "${world_dir}/mod_storage/package_smoke")
if(NOT EXISTS "${world_dir}/world.mt")
	message(FATAL_ERROR "The first-run test did not persist world and mod data")
endif()
if(WIN32)
	if(NOT EXISTS "${user_dir}/minetest.conf")
		message(FATAL_ERROR "The first-run test did not copy the packaged config into user data")
	endif()
	file(READ "${user_dir}/minetest.conf" copied_config)
	if(NOT copied_config MATCHES "standalone_gameid = ${GAME_ID}")
		message(FATAL_ERROR "The copied user configuration does not select the packaged game")
	endif()
endif()
if(EXISTS "${mod_storage_db}")
	file(READ "${mod_storage_db}" saved_data HEX)
	string(FIND "${saved_data}" "7361766564" saved_data_index)
elseif(EXISTS "${mod_storage_file}")
	file(READ "${mod_storage_file}" saved_data)
	string(FIND "${saved_data}" "saved" saved_data_index)
else()
	set(saved_data_index -1)
endif()
if(saved_data_index EQUAL -1)
	message(FATAL_ERROR "The first-run test did not save its mod-storage value")
endif()

message(STATUS "Packaged game created a world and persisted mod data")
