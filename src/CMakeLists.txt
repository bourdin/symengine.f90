set(SRC
    conversion.f90
    exceptions.f90
    symengine_interface.f90
    symengine_basic.f90
    symengine_rational.f90
    symengine_symbol.f90
    functions.f90
    constants.f90
    dense_matrix.f90
    sets.f90
    lambda_double.f90
    symengine.f90
    )
# The symengine_llvm module only exists if SymEngine was built with LLVM
if (HAVE_SYMENGINE_LLVM)
    list(APPEND SRC llvm_double.f90)
endif()
add_library(symengine_f90 ${SRC})
target_link_libraries(symengine_f90 ${SYMENGINE_LIBRARIES})

install(TARGETS symengine_f90 DESTINATION lib)
