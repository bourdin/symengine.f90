# symengine.f90

Fortran wrappers of SymEngine

## Installation

Install SymEngine (0.16.0 or later):

    cmake -DCMAKE_INSTALL_PREFIX=/some/path .
    make
    make install

Install SymEngine.f90:

    cmake -DCMAKE_PREFIX_PATH=/some/path .
    make
    make install

### Using fpm

fpm does not know how SymEngine was built, so the libraries to link must be
given with `--link-flag`: `-lsymengine`, followed, for a static SymEngine (the
default), by the libraries it was built with (e.g. `-lgmp`, `-lLLVM`, `-lflint`,
`-lmpfr`) and the C++ runtime. For example, for a SymEngine installed in
`/some/path` and built with GMP and LLVM:

On Linux (fpm passes `--link-flag` before the object files, so the GNU linker
needs `--whole-archive` to keep SymEngine):

    fpm test --link-flag "-L/some/path/lib \
        -Wl,--whole-archive -lsymengine -Wl,--no-whole-archive \
        -L$(llvm-config --libdir) -lgmp -lLLVM -lstdc++"

On macOS, with GMP and LLVM from Homebrew:

    fpm test --link-flag "-L/some/path/lib \
        -L$(brew --prefix)/lib -L$(brew --prefix llvm)/lib -lsymengine -lgmp -lLLVM -lc++"

If SymEngine was built without LLVM, leave out `-lLLVM` and its directory. The
`symengine_llvm` module (see below) can then not be used.

## Numerical functions

`LambdaRealDoubleVisitor` turns expressions into a numerical function. Its
procedures follow the C API of SymEngine:

```fortran
use symengine
type(Basic) :: x, y
type(LambdaRealDoubleVisitor) :: f
real(c_double) :: out(1), inps(2, 100), outs(1, 100)

x = Symbol('x')
y = Symbol('y')
call f%init([ptr(x), ptr(y)], [ptr(x**2 + y**2)])   ! or arrays of type(Basic)
call f%call(out, [1.0d0, 2.0d0])                    ! one point
call f%call_batch(outs, inps)                       ! one point per column
```

`init` has an optional argument `cse` (common subexpression elimination). A
visitor cannot be copied, and each thread needs its own.

If SymEngine was built with LLVM (`WITH_LLVM=ON`), the module `symengine_llvm`
provides `LLVMDoubleVisitor`, which compiles the expressions. It is used in the
same way. `init` has an additional optional argument `opt_level` (3 by default),
and `get_function` returns the compiled function, whose arguments are in the
order `(inps, outs)`, as in C:

```fortran
use symengine
use symengine_llvm
type(LLVMDoubleVisitor) :: g
procedure(llvm_double_function), pointer :: fn

call g%init([ptr(x), ptr(y)], [ptr(x**2 + y**2)])
call g%get_function(fn)
call fn([1.0d0, 2.0d0], out)
```

Without LLVM, this module does not exist, and a program that uses it does not
compile.

The `example` directory has a complete program for each visitor:
`eval_xy_lambda.f90` evaluates an expression typed by the user, and
`tabulate_llvm.f90` passes the compiled function to another subroutine. CMake
builds them with the library, the second one only if SymEngine has LLVM.
