include_directories(${PROJECT_BINARY_DIR}/src)

add_executable(eval_xy_lambda eval_xy_lambda.f90)
target_link_libraries(eval_xy_lambda symengine_f90)

if (HAVE_SYMENGINE_LLVM)
    add_executable(tabulate_llvm tabulate_llvm.f90)
    target_link_libraries(tabulate_llvm symengine_f90)
endif()
