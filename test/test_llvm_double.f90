program test_llvm_double
    use symengine
    use symengine_llvm
    use iso_c_binding, only: c_double

    implicit none

    call test_call()
    call test_call_batch()
    call test_basic_array()
    call test_get_function()

    print *, "Finishing"

    contains

    subroutine assert_close(a, b)
        real(c_double), intent(in) :: a, b
        if (abs(a - b) > 1e-12_c_double) then
            print *, a, " /= ", b
            error stop "Not equal"
        end if
    end subroutine

    subroutine test_call()
        type(Basic) :: x, y
        type(LLVMDoubleVisitor) :: f
        real(c_double) :: outs(1)
        real(c_double), parameter :: vals(3) = [-1.0_c_double, 0.0_c_double, 1.0_c_double]
        integer :: c, i, j

        x = Symbol('x')
        y = Symbol('y')
        do c = 0, 1
            call f%init([ptr(x), ptr(y)], [ptr(parse('x^2 + y^2'))], cse=(c == 1), opt_level=2)
            do i = 1, 3
                do j = 1, 3
                    call f%call(outs, [vals(i), vals(j)])
                    call assert_close(outs(1), vals(i)**2 + vals(j)**2)
                end do
            end do
        end do
        print *, "test_call: success"
    end subroutine

    subroutine test_call_batch()
        type(Basic) :: x, y, z
        type(LLVMDoubleVisitor) :: f
        real(c_double) :: inps(3, 2), outs(2, 2)

        x = Symbol('x')
        y = Symbol('y')
        z = Symbol('z')
        ! r = x + y*z + (y*z)**2, s = 2*x + y*z + (y*z)**2
        call f%init([ptr(x), ptr(y), ptr(z)], &
                    [ptr(x + y*z + (y*z)**2), ptr(2*x + y*z + (y*z)**2)], cse=.true.)
        inps(:, 1) = [1.5_c_double, 2.0_c_double, 3.0_c_double]
        inps(:, 2) = [1.0_c_double, 1.0_c_double, 1.0_c_double]
        call f%call_batch(outs, inps)
        call assert_close(outs(1, 1), 43.5_c_double)
        call assert_close(outs(2, 1), 45.0_c_double)
        call assert_close(outs(1, 2), 3.0_c_double)
        call assert_close(outs(2, 2), 4.0_c_double)
        print *, "test_call_batch: success"
    end subroutine

    subroutine test_basic_array()
        type(Basic) :: args(2), exprs(2)
        type(LLVMDoubleVisitor) :: f
        real(c_double) :: outs(2)

        args(1) = Symbol('x')
        args(2) = Symbol('y')
        exprs(1) = sin(args(1)) * args(2)
        exprs(2) = args(1) + args(2)**2
        call f%init(args, exprs)
        call f%call(outs, [1.0_c_double, 2.0_c_double])
        call assert_close(outs(1), sin(1.0_c_double) * 2.0_c_double)
        call assert_close(outs(2), 5.0_c_double)

        ! Initializing again frees the previous function
        call f%init(args, exprs(2:2))
        call f%call(outs(1:1), [1.0_c_double, 2.0_c_double])
        call assert_close(outs(1), 5.0_c_double)
        print *, "test_basic_array: success"
    end subroutine

    subroutine test_get_function()
        type(Basic) :: x, y
        type(LLVMDoubleVisitor) :: f
        procedure(llvm_double_function), pointer :: fn
        real(c_double) :: outs(1)

        x = Symbol('x')
        y = Symbol('y')
        call f%init([ptr(x), ptr(y)], [ptr(x**2 + y**2)])
        call f%get_function(fn)
        call fn([3.0_c_double, 4.0_c_double], outs)
        call assert_close(outs(1), 25.0_c_double)
        print *, "test_get_function: success"
    end subroutine

end program
