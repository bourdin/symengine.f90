! Asks for an expression of x and y, compiles it with LLVM, and passes the
! compiled function to a subroutine that tabulates it.
! Requires SymEngine built with LLVM.
program tabulate_llvm
    use iso_c_binding, only: c_double
    use symengine
    use symengine_llvm

    implicit none

    real(c_double), parameter :: vals(3) = [-1, 0, 1]
    character(len=1000) :: line
    type(Basic) :: x, y, expr
    type(LLVMDoubleVisitor) :: g
    procedure(llvm_double_function), pointer :: fn

    print '(a)', "Expression of x and y, e.g. x**2 + sin(y):"
    read '(a)', line

    x = Symbol('x')
    y = Symbol('y')
    expr = parse(line)

    call g%init([ptr(x), ptr(y)], [ptr(expr)])
    call g%get_function(fn)     ! valid as long as g is not freed or initialized again
    call tabulate(fn, vals, vals)

contains

    ! Prints f(x, y) for all the combinations of xs and ys. It does not depend
    ! on SymEngine: f can be any subroutine with this interface.
    subroutine tabulate(f, xs, ys)
        procedure(llvm_double_function) :: f
        real(c_double), dimension(:), intent(in) :: xs, ys
        real(c_double) :: res(1)
        integer :: i, j

        print '(2a10, a24)', "x", "y", "f(x, y)"
        do i = 1, size(xs)
            do j = 1, size(ys)
                call f([xs(i), ys(j)], res)
                print '(2f10.4, es24.15)', xs(i), ys(j), res(1)
            end do
        end do
    end subroutine

end program
