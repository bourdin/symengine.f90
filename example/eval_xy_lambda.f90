! Asks for an expression of x and y, and evaluates it for x and y in (-1, 0, 1)
! with LambdaRealDoubleVisitor. Works with any SymEngine.
program eval_xy_lambda
    use iso_c_binding, only: c_double
    use symengine

    implicit none

    real(c_double), parameter :: vals(3) = [-1, 0, 1]
    character(len=1000) :: line
    type(Basic) :: x, y, expr
    type(LambdaRealDoubleVisitor) :: f
    real(c_double) :: inps(2, 9), outs(1, 9)
    integer :: i, j

    print '(a)', "Expression of x and y, e.g. x**2 + sin(y):"
    read '(a)', line

    x = Symbol('x')
    y = Symbol('y')
    expr = parse(line)

    ! One point per column: inps(1, :) is x and inps(2, :) is y
    do i = 1, 3
        do j = 1, 3
            inps(:, 3 * (i - 1) + j) = [vals(i), vals(j)]
        end do
    end do

    ! Builds a tree of C++ functions
    call f%init([ptr(x), ptr(y)], [ptr(expr)])
    call f%call_batch(outs, inps)

    print '(2a6, a24)', "x", "y", "value"
    do i = 1, 9
        print '(2f6.1, es24.15)', inps(:, i), outs(1, i)
    end do
end program
